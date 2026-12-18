import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/common.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  String? _fileName;
  String? _fileData;
  int _fileSize = 0;

  void _downloadBackup() {
    openExternal(Api.backupDownloadUrl);
  }

  Future<void> _pickFile() async {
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
    setState(() {
      _fileName = file.name;
      _fileSize = file.size;
      _fileData = file.dataUrl;
    });
  }

  String get _fileSizeLabel {
    if (_fileSize <= 0) return '';
    if (_fileSize >= 1024 * 1024) {
      return '${(_fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(_fileSize / 1024).ceil()} KB';
  }

  Future<void> _restore() async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    if (_fileData == null) {
      showAppSnack(
        context,
        'Sila pilih fail sandaran (.sql) terlebih dahulu.',
        error: true,
      );
      return;
    }
    var restored = 0;
    final formKey = GlobalKey<_PasswordActionFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Pulihkan Sandaran',
      subtitle: _fileName,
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
            data: _fileData!,
          );
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(
        context,
        'Sandaran berjaya dipulihkan ($restored penyataan).',
      );
      setState(() {
        _fileName = null;
        _fileData = null;
        _fileSize = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          eyebrow: 'Sistem · Sandaran',
          title: 'Sandaran & Pemulihan',
          subtitle: 'Muat turun salinan pangkalan data MYAMANAH sebagai fail .sql, atau pulihkan data daripada fail sandaran sedia ada.',
        ),
        const SizedBox(height: 22),
        SectionCard(
          title: 'Buat Sandaran',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sandaran merangkumi semua jadual pangkalan data dalam satu fail .sql bertanda MYAMANAH. Simpan fail ini di tempat yang selamat.',
                style: T.bodySm.copyWith(
                  fontSize: 12,
                  color: AppColors.inkSoft,
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Muat Turun Sandaran',
                icon: Icons.download_rounded,
                onTap: _downloadBackup,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: 'Pulihkan Sandaran',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const InfoBanner(
                text: 'Pemulihan akan menggantikan semua jadual dan data semasa dengan kandungan fail sandaran. Kata laluan akaun anda diperlukan untuk meneruskan.',
                icon: Icons.warning_amber_rounded,
                tone: StatusTone.warning,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  GhostButton(
                    label: _fileName == null ? 'Pilih Fail .sql' : 'Tukar Fail',
                    icon: Icons.upload_file_rounded,
                    onTap: _pickFile,
                  ),
                  if (_fileName != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFC),
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.description_rounded,
                            size: 15,
                            color: AppColors.brand,
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 300),
                            child: Text(
                              _fileName!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.label.copyWith(
                                fontSize: 11,
                                color: AppColors.inkSoft,
                              ),
                            ),
                          ),
                          if (_fileSizeLabel.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Text(
                              _fileSizeLabel,
                              style: T.bodySm.copyWith(
                                fontSize: 10,
                                color: AppColors.faint,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  PrimaryButton(
                    label: 'Pulihkan',
                    icon: Icons.restore_rounded,
                    color: AppColors.danger,
                    onTap: _fileName == null ? null : _restore,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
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
