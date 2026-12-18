import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/common.dart';

class SistemPage extends StatefulWidget {
  const SistemPage({super.key});

  @override
  State<SistemPage> createState() => _SistemPageState();
}

class _SistemPageState extends State<SistemPage> {
  final _iso = TextEditingController();
  final _name = TextEditingController();
  final _version = TextEditingController();
  final _smtpHost = TextEditingController();
  final _smtpPort = TextEditingController();
  final _smtpEmail = TextEditingController();
  final _smtpPassw = TextEditingController();
  final _ftpHost = TextEditingController();
  final _ftpPort = TextEditingController();
  final _ftpEncryption = TextEditingController();
  final _ftpUsername = TextEditingController();
  final _ftpPassw = TextEditingController();
  final _dbHost = TextEditingController();
  final _dbName = TextEditingController();
  final _dbUser = TextEditingController();
  final _dbPassw = TextEditingController();
  final _ivoterUrl = TextEditingController();
  final _ivoterKey = TextEditingController();
  final _sisUrl = TextEditingController();
  final _sisKey = TextEditingController();
  final _fbProjectId = TextEditingController();
  final _fbApiKey = TextEditingController();
  final _fbAuthDomain = TextEditingController();
  final _fbAppId = TextEditingController();
  final _fbSenderId = TextEditingController();
  final _fbMeasurementId = TextEditingController();
  final _fbVapidKey = TextEditingController();
  final _fbServiceAccount = TextEditingController();
  final _sqlServiceId = TextEditingController();
  final _sqlLocation = TextEditingController();
  final _sqlInstanceId = TextEditingController();
  final _sqlDatabase = TextEditingController();

  SystemSettings? _settings;
  bool _loading = true;
  bool _error = false;
  bool _savingLive = false;
  bool _savingBasic = false;
  bool _savingApis = false;
  bool _savingFirebase = false;
  bool _uploadingLogo = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final controller in [
      _iso,
      _name,
      _version,
      _smtpHost,
      _smtpPort,
      _smtpEmail,
      _smtpPassw,
      _ftpHost,
      _ftpPort,
      _ftpEncryption,
      _ftpUsername,
      _ftpPassw,
      _dbHost,
      _dbName,
      _dbUser,
      _dbPassw,
      _ivoterUrl,
      _ivoterKey,
      _sisUrl,
      _sisKey,
      _fbProjectId,
      _fbApiKey,
      _fbAuthDomain,
      _fbAppId,
      _fbSenderId,
      _fbMeasurementId,
      _fbVapidKey,
      _fbServiceAccount,
      _sqlServiceId,
      _sqlLocation,
      _sqlInstanceId,
      _sqlDatabase,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final session = AppSession.instance.user;
    if (session == null) {
      setState(() {
        _error = true;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final settings = await Api.systemSettings(user: session.id);
      if (!mounted) return;
      _fill(settings);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  void _fill(SystemSettings settings) {
    setState(() {
      _settings = settings;
      _iso.text = settings.iso;
      _name.text = settings.name;
      _version.text = settings.version;
      _smtpHost.text = settings.smtpHost;
      _smtpPort.text = settings.smtpPort;
      _smtpEmail.text = settings.smtpEmail;
      _ftpHost.text = settings.ftpHost;
      _ftpPort.text = settings.ftpPort;
      _ftpEncryption.text = settings.ftpEncryption;
      _ftpUsername.text = settings.ftpUsername;
      _dbHost.text = settings.dbHost;
      _dbName.text = settings.dbName;
      _dbUser.text = settings.dbUser;
      _ivoterUrl.text = settings.ivoterApiUrl;
      _sisUrl.text = settings.sisAhliV1ApiUrl;
      _fbProjectId.text = settings.firebaseProjectId;
      _fbApiKey.text = settings.firebaseApiKey;
      _fbAuthDomain.text = settings.firebaseAuthDomain;
      _fbAppId.text = settings.firebaseAppId;
      _fbSenderId.text = settings.firebaseSenderId;
      _fbMeasurementId.text = settings.firebaseMeasurementId;
      _fbVapidKey.text = settings.firebaseVapidKey;
      _sqlServiceId.text = settings.sqlConnectServiceId;
      _sqlLocation.text = settings.sqlConnectLocation;
      _sqlInstanceId.text = settings.sqlConnectInstanceId;
      _sqlDatabase.text = settings.sqlConnectDatabase;
      _smtpPassw.clear();
      _ftpPassw.clear();
      _dbPassw.clear();
      _ivoterKey.clear();
      _sisKey.clear();
      _fbServiceAccount.clear();
      _loading = false;
    });
  }

  Future<void> _pickLogo() async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final picked = await pickFileData(
      accept: '.png,.jpg,.jpeg,.webp',
      maxBytes: 3 * 1024 * 1024,
    );
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz logo melebihi 3MB.', error: true);
      return;
    }
    final data = picked.file?.dataUrl;
    if (data == null) return;
    setState(() => _uploadingLogo = true);
    try {
      await Api.uploadProjectLogo(user: session.id, owner: false, data: data);
      final settings = await Api.systemSettings(user: session.id);
      if (!mounted) return;
      _fill(settings);
      showAppSnack(context, 'Logo projek berjaya dimuat naik.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploadingLogo = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingLogo = false);
      showAppSnack(
        context,
        'Logo gagal dimuat naik. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Future<void> _runPasswordDialog({
    required String title,
    required String subtitle,
    required Future<SystemSettings> Function(String password) action,
    required String success,
  }) async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final formKey = GlobalKey<_PasswordActionFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: title,
      subtitle: subtitle,
      width: 460,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Sahkan & Simpan',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PasswordActionForm(
        key: formKey,
        note: 'Pengesahan kata laluan akaun pentadbir diperlukan untuk menyimpan perubahan.',
        action: (password) async {
          final settings = await action(password);
          if (!mounted) return;
          _fill(settings);
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, success);
    }
  }

  Future<void> _toggleLive(bool live) async {
    final session = AppSession.instance.user;
    if (session == null) return;
    setState(() => _savingLive = true);
    await _runPasswordDialog(
      title: live ? 'Hidupkan Mod LIVE' : 'Masuk Mod MAINTENANCE',
      subtitle: live
          ? 'Semua pengguna boleh log masuk semula.'
          : 'Hanya pentadbir boleh log masuk.',
      action: (password) => Api.updateSystemLive(
        user: session.id,
        password: password,
        live: live,
      ),
      success: live
          ? 'Sistem kini dalam mod LIVE.'
          : 'Sistem kini dalam mod MAINTENANCE.',
    );
    if (mounted) setState(() => _savingLive = false);
  }

  Future<void> _saveBasic() async {
    final session = AppSession.instance.user;
    if (session == null) return;
    if (_iso.text.trim().isEmpty ||
        _name.text.trim().isEmpty ||
        _version.text.trim().isEmpty) {
      showAppSnack(
        context,
        'Sila lengkapkan ISO, nama dan versi projek.',
        error: true,
      );
      return;
    }
    if (_smtpEmail.text.trim().isNotEmpty && !_smtpEmail.text.contains('@')) {
      showAppSnack(context, 'Format e-mel SMTP tidak sah.', error: true);
      return;
    }
    final portOk = RegExp(r'^[0-9]{1,5}$');
    for (final port in [_smtpPort.text.trim(), _ftpPort.text.trim()]) {
      if (port.isNotEmpty && !portOk.hasMatch(port)) {
        showAppSnack(context, 'Nombor port tidak sah.', error: true);
        return;
      }
    }
    setState(() => _savingBasic = true);
    await _runPasswordDialog(
      title: 'Simpan Tetapan Asas',
      subtitle: _iso.text.trim(),
      action: (password) => Api.updateSystemBasic(
        user: session.id,
        password: password,
        iso: _iso.text.trim(),
        name: _name.text.trim(),
        version: _version.text.trim(),
        smtpHost: _smtpHost.text.trim(),
        smtpPort: _smtpPort.text.trim(),
        smtpEmail: _smtpEmail.text.trim(),
        ftpHost: _ftpHost.text.trim(),
        ftpPort: _ftpPort.text.trim(),
        ftpEncryption: _ftpEncryption.text.trim(),
        ftpUsername: _ftpUsername.text.trim(),
        dbHost: _dbHost.text.trim(),
        dbName: _dbName.text.trim(),
        dbUser: _dbUser.text.trim(),
        smtpPassw: _smtpPassw.text,
        ftpPassw: _ftpPassw.text,
        dbPassw: _dbPassw.text,
      ),
      success: 'Tetapan asas berjaya disimpan.',
    );
    if (mounted) setState(() => _savingBasic = false);
  }

  Future<void> _saveApis() async {
    final session = AppSession.instance.user;
    if (session == null) return;
    for (final url in [_ivoterUrl.text.trim(), _sisUrl.text.trim()]) {
      if (url.isNotEmpty &&
          !RegExp(r'^https?://', caseSensitive: false).hasMatch(url)) {
        showAppSnack(
          context,
          'URL API mesti bermula dengan http:// atau https://.',
          error: true,
        );
        return;
      }
    }
    setState(() => _savingApis = true);
    await _runPasswordDialog(
      title: 'Simpan Tetapan API',
      subtitle: 'iVoter & Sistem Keahlian V1',
      action: (password) => Api.updateSystemApis(
        user: session.id,
        password: password,
        ivoterApiUrl: _ivoterUrl.text.trim(),
        sisAhliV1ApiUrl: _sisUrl.text.trim(),
        ivoterApiKey: _ivoterKey.text,
        sisAhliV1ApiKey: _sisKey.text,
      ),
      success: 'Tetapan API berjaya disimpan.',
    );
    if (mounted) setState(() => _savingApis = false);
  }

  Future<void> _saveFirebase() async {
    final session = AppSession.instance.user;
    if (session == null) return;
    final projectId = _fbProjectId.text.trim();
    final apiKey = _fbApiKey.text.trim();
    if ((projectId.isEmpty) != (apiKey.isEmpty)) {
      showAppSnack(
        context,
        'Project ID dan Web API Key Firebase perlu diisi bersama.',
        error: true,
      );
      return;
    }
    final serviceAccount = _fbServiceAccount.text.trim();
    if (serviceAccount.isNotEmpty &&
        (!serviceAccount.startsWith('{') || !serviceAccount.endsWith('}'))) {
      showAppSnack(
        context,
        'Service account mesti dalam format JSON yang sah.',
        error: true,
      );
      return;
    }
    setState(() => _savingFirebase = true);
    await _runPasswordDialog(
      title: 'Simpan Tetapan Firebase',
      subtitle: 'Firebase Authentication & SQL Connect',
      action: (password) => Api.updateSystemFirebase(
        user: session.id,
        password: password,
        firebaseProjectId: projectId,
        firebaseApiKey: apiKey,
        firebaseAuthDomain: _fbAuthDomain.text.trim(),
        firebaseAppId: _fbAppId.text.trim(),
        firebaseSenderId: _fbSenderId.text.trim(),
        firebaseMeasurementId: _fbMeasurementId.text.trim(),
        firebaseVapidKey: _fbVapidKey.text.trim(),
        sqlConnectServiceId: _sqlServiceId.text.trim(),
        sqlConnectLocation: _sqlLocation.text.trim(),
        sqlConnectInstanceId: _sqlInstanceId.text.trim(),
        sqlConnectDatabase: _sqlDatabase.text.trim(),
        firebaseServiceAccount: serviceAccount,
      ),
      success: 'Tetapan Firebase berjaya disimpan.',
    );
    if (mounted) setState(() => _savingFirebase = false);
  }

  void _downloadBackup() {
    openExternal(Api.backupDownloadUrl);
  }

  Future<void> _restoreBackup() async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final picked = await pickFileData(
      accept: '.sql',
      maxBytes: 40 * 1024 * 1024,
    );
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz fail sandaran melebihi 40MB.', error: true);
      return;
    }
    final file = picked.file;
    if (file == null) return;
    final data = file.dataUrl;
    final name = file.name;
    var restored = 0;
    final formKey = GlobalKey<_PasswordActionFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Pulihkan Sandaran',
      subtitle: name,
      width: 460,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Pulihkan Sandaran',
          icon: Icons.restore_rounded,
          color: AppColors.danger,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PasswordActionForm(
        key: formKey,
        note: 'Pemulihan akan menimpa semua jadual dan data semasa. Tindakan ini tidak boleh dibatalkan.',
        action: (password) async {
          restored = await Api.restoreBackup(
            user: session.id,
            password: password,
            data: data,
          );
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(
        context,
        'Sandaran berjaya dipulihkan ($restored penyataan).',
      );
      _load();
    }
  }

  Widget _setBadge(bool set) {
    return StatusChip(
      label: set ? 'SET' : 'KOSONG',
      tone: set ? StatusTone.success : StatusTone.neutral,
      showDot: false,
    );
  }

  Widget _basicBox() {
    final settings = _settings;
    final live = _settings?.isLive ?? true;
    return SectionCard(
      title: 'Basic Setting',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingBasic,
        onTap: _loading || _savingBasic ? null : _saveBasic,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(label: 'Nama projek', controller: _name),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(label: 'ISO projek', controller: _iso),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(label: 'Versi', controller: _version),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _LogoTile(
            label: 'LOGO PROJEK',
            note: 'Dipaparkan pada dokumen PDF, eksport dan laporan projek.',
            url: (settings?.logo ?? '').isEmpty
                ? null
                : Api.projectLogoUrl(version: settings!.logo),
            icon: Icons.work_outline_rounded,
            busy: _uploadingLogo,
            onUpload: _pickLogo,
          ),
          const SizedBox(height: 22),
          Text('Mod sistem', style: T.micro.copyWith(color: AppColors.ink)),
          const SizedBox(height: 10),
          Row(
            children: [
              Switch(
                value: live,
                activeTrackColor: AppColors.brand,
                onChanged: _savingLive ? null : (value) => _toggleLive(value),
              ),
              const SizedBox(width: 10),
              StatusChip(
                label: live ? 'LIVE' : 'MAINTENANCE',
                tone: live ? StatusTone.success : StatusTone.danger,
                showDot: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  live
                      ? 'Sistem beroperasi seperti biasa.'
                      : 'Hanya akaun pentadbir boleh log masuk.',
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              if (_savingLive)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Apabila dimatikan, semua pengguna selain pentadbir akan dikeluarkan dan melihat mesej penyelenggaraan di halaman log masuk.',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dbBox() {
    final settings = _settings;
    return SectionCard(
      title: 'DB Setting',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingBasic,
        onTap: _loading || _savingBasic ? null : _saveBasic,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'DB host',
                  hint: 'localhost',
                  controller: _dbHost,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Nama pangkalan data',
                  controller: _dbName,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Nama pengguna DB',
                  controller: _dbUser,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Kata laluan DB',
                  hint: 'Biarkan kosong untuk kekalkan',
                  controller: _dbPassw,
                  obscure: true,
                  labelTrailing: _setBadge(settings?.hasDbPassw ?? false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: GhostButton(
                  label: 'Sandaran',
                  icon: Icons.download_rounded,
                  expand: true,
                  onTap: _downloadBackup,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GhostButton(
                  label: 'Pemulihan',
                  icon: Icons.restore_rounded,
                  expand: true,
                  danger: true,
                  onTap: _restoreBackup,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Sambungan pangkalan data utama sistem.',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _smtpBox() {
    final settings = _settings;
    return SectionCard(
      title: 'SMTP Setting',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingBasic,
        onTap: _loading || _savingBasic ? null : _saveBasic,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: AppTextField(
                  label: 'SMTP host',
                  hint: 'mail.myamanah.my',
                  controller: _smtpHost,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 1,
                child: AppTextField(
                  label: 'Port',
                  hint: '465',
                  controller: _smtpPort,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'E-mel SMTP',
            hint: 'sekretariat@amanah.org.my',
            controller: _smtpEmail,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Kata laluan SMTP',
            hint: 'Biarkan kosong untuk kekalkan',
            controller: _smtpPassw,
            obscure: true,
            labelTrailing: _setBadge(settings?.hasSmtpPassw ?? false),
          ),
          const SizedBox(height: 14),
          Text(
            'Pelayan mel keluar untuk notifikasi dan e-mel sistem.',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ftpBox() {
    final settings = _settings;
    return SectionCard(
      title: 'FTP Setting',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingBasic,
        onTap: _loading || _savingBasic ? null : _saveBasic,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: AppTextField(
                  label: 'FTP host',
                  hint: 'ftp.myamanah.my',
                  controller: _ftpHost,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 1,
                child: AppTextField(
                  label: 'Port',
                  hint: '21',
                  controller: _ftpPort,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Penyulitan',
                  hint: 'ftp / ftps',
                  controller: _ftpEncryption,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Nama pengguna FTP',
                  controller: _ftpUsername,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Kata laluan FTP',
            hint: 'Biarkan kosong untuk kekalkan',
            controller: _ftpPassw,
            obscure: true,
            labelTrailing: _setBadge(settings?.hasFtpPassw ?? false),
          ),
          const SizedBox(height: 14),
          Text(
            'Akses pelayan fail untuk muat naik dan sandaran sistem.',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _ivoterBox() {
    final settings = _settings;
    return SectionCard(
      title: 'iVoter API',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingApis,
        onTap: _loading || _savingApis ? null : _saveApis,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'iVoter API URL',
            hint: 'https://',
            controller: _ivoterUrl,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'iVoter API Key',
            hint: 'Biarkan kosong untuk kekalkan',
            controller: _ivoterKey,
            obscure: true,
            labelTrailing: _setBadge(settings?.hasIvoterApiKey ?? false),
          ),
          const SizedBox(height: 14),
          Text(
            'Kelayakan pengundi SPR untuk pengesahan keahlian.',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sisBox() {
    final settings = _settings;
    return SectionCard(
      title: 'Sistem Keahlian V1 API',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingApis,
        onTap: _loading || _savingApis ? null : _saveApis,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Sistem Keahlian V1 API URL',
            hint: 'https://',
            controller: _sisUrl,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Sistem Keahlian V1 API Key',
            hint: 'Biarkan kosong untuk kekalkan',
            controller: _sisKey,
            obscure: true,
            labelTrailing: _setBadge(settings?.hasSisAhliV1ApiKey ?? false),
          ),
          const SizedBox(height: 14),
          Text(
            'Rekod keahlian rasmi untuk pengesahan ahli.',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _firebaseBox() {
    final settings = _settings;
    final enabled = settings?.firebaseEnabled ?? false;
    return SectionCard(
      title: 'Firebase & SQL Connect',
      trailing: PrimaryButton(
        label: 'Simpan',
        icon: Icons.check_rounded,
        busy: _savingFirebase,
        onTap: _loading || _savingFirebase ? null : _saveFirebase,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StatusChip(
                label: enabled ? 'FIREBASE AKTIF' : 'FIREBASE BELUM AKTIF',
                tone: enabled ? StatusTone.success : StatusTone.neutral,
                showDot: false,
              ),
              const SizedBox(width: 10),
              Text(
                'Log masuk, OTP push FCM, pengesahan e-mel & telefon',
                style: T.bodySm.copyWith(
                  fontSize: 10.5,
                  color: AppColors.faint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Firebase project ID',
                  hint: 'myamanah-prod',
                  controller: _fbProjectId,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Web API key',
                  controller: _fbApiKey,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Auth domain',
                  hint: 'project.firebaseapp.com',
                  controller: _fbAuthDomain,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'App ID',
                  hint: '1:123:web:abc',
                  controller: _fbAppId,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Messaging sender ID',
                  controller: _fbSenderId,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Measurement ID',
                  hint: 'G-XXXXXXX',
                  controller: _fbMeasurementId,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'FCM Web Push VAPID key',
            hint: 'Kunci awam Web Push certificate (Firebase Console)',
            controller: _fbVapidKey,
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Service account JSON',
            hint: 'Biarkan kosong untuk kekalkan',
            controller: _fbServiceAccount,
            maxLines: 4,
            labelTrailing: _setBadge(
              settings?.hasFirebaseServiceAccount ?? false,
            ),
          ),
          const SizedBox(height: 4),
          if ((settings?.firebaseServiceAccountEmail ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 6),
              child: Text(
                'Akaun servis: ${settings!.firebaseServiceAccountEmail}',
                style: T.bodySm.copyWith(
                  fontSize: 10.5,
                  color: AppColors.inkSoft,
                ),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'SQL Connect service ID',
                  hint: 'v3myamanah-service',
                  controller: _sqlServiceId,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Lokasi',
                  hint: 'asia-southeast1',
                  controller: _sqlLocation,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  label: 'Cloud SQL instance ID',
                  controller: _sqlInstanceId,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppTextField(
                  label: 'Nama pangkalan data',
                  hint: 'v3myamanah',
                  controller: _sqlDatabase,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Kunci disimpan di pelayan (jadual project) dan tidak didedahkan kepada klien. Bila Firebase aktif, log masuk e-mel, Google, pengesahan e-mel/telefon menggunakan Firebase; kod OTP telefon dihantar melalui notifikasi push FCM (perlukan service account JSON dan VAPID key).',
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.faint,
              height: 1.6,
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
        PageHeader(
          eyebrow: 'Sistem · Tetapan Sistem',
          title: 'Tetapan Sistem',
          subtitle: 'Konfigurasi utama sistem, mod operasi dan integrasi API. Setiap perubahan memerlukan kata laluan akaun pentadbir.',
        ),
        const SizedBox(height: 22),
        if (_loading)
          const SectionCard(
            title: 'Memuatkan',
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 44),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ),
            ),
          )
        else if (_error)
          SectionCard(
            title: 'Ralat',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: Column(
                children: [
                  Text(
                    'Gagal memuatkan tetapan sistem.',
                    style: T.bodySm.copyWith(
                      fontSize: 12,
                      color: AppColors.faint,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GhostButton(
                    label: 'Cuba lagi',
                    icon: Icons.refresh_rounded,
                    small: true,
                    onTap: _load,
                  ),
                ],
              ),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 980;
              final basic = _basicBox();
              final smtp = _smtpBox();
              final ftp = _ftpBox();
              final db = _dbBox();
              final ivoter = _ivoterBox();
              final sis = _sisBox();
              final firebase = _firebaseBox();
              if (!wide) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    basic,
                    const SizedBox(height: 18),
                    db,
                    const SizedBox(height: 18),
                    smtp,
                    const SizedBox(height: 18),
                    ftp,
                    const SizedBox(height: 18),
                    ivoter,
                    const SizedBox(height: 18),
                    sis,
                    const SizedBox(height: 18),
                    firebase,
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: basic),
                      const SizedBox(width: 18),
                      Expanded(flex: 6, child: db),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: smtp),
                      const SizedBox(width: 18),
                      Expanded(flex: 6, child: ftp),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: ivoter),
                      const SizedBox(width: 18),
                      Expanded(flex: 6, child: sis),
                    ],
                  ),
                  const SizedBox(height: 18),
                  firebase,
                ],
              );
            },
          ),
      ],
    );
  }
}

class _LogoTile extends StatelessWidget {
  const _LogoTile({
    required this.label,
    required this.note,
    required this.url,
    required this.icon,
    required this.busy,
    required this.onUpload,
  });

  final String label;
  final String note;
  final String? url;
  final IconData icon;
  final bool busy;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final imageUrl = url;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: imageUrl == null
                ? Icon(icon, size: 26, color: AppColors.faint)
                : Image.network(
                    imageUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) =>
                        Icon(icon, size: 26, color: AppColors.faint),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: T.micro.copyWith(color: AppColors.ink)),
                const SizedBox(height: 4),
                Text(
                  note,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                GhostButton(
                  label: busy
                      ? 'Memuat naik...'
                      : (imageUrl == null ? 'Muat Naik' : 'Tukar Logo'),
                  icon: Icons.upload_rounded,
                  small: true,
                  onTap: busy ? null : onUpload,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PasswordActionForm extends StatefulWidget {
  const _PasswordActionForm({super.key, required this.action, this.note});

  final Future<void> Function(String password) action;
  final String? note;

  @override
  State<_PasswordActionForm> createState() => _PasswordActionFormState();
}

class _PasswordActionFormState extends State<_PasswordActionForm> {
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
    try {
      await widget.action(_password.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.errors['password'] == null ? error.message : null;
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
        if (widget.note != null) ...[
          const SizedBox(height: 12),
          Text(
            widget.note!,
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
        ],
      ],
    );
  }
}
