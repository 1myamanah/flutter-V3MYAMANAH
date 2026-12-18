import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/common.dart';

class OrganisasiPage extends StatefulWidget {
  const OrganisasiPage({super.key});

  @override
  State<OrganisasiPage> createState() => _OrganisasiPageState();
}

class _OrganisasiPageState extends State<OrganisasiPage> {
  final _name = TextEditingController();
  final _ref = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _web = TextEditingController();
  final _address = TextEditingController();
  bool _loading = true;
  bool _error = false;
  bool _uploadingOwner = false;
  ProjectInfo? _project;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _ref.dispose();
    _tel.dispose();
    _email.dispose();
    _web.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final project = await Api.project();
      if (!mounted) return;
      _fill(project);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  void _fill(ProjectInfo project) {
    setState(() {
      _project = project;
      _name.text = project.ownerName;
      _ref.text = project.ownerRefNo;
      _tel.text = project.ownerTel;
      _email.text = project.ownerEmail;
      _web.text = project.ownerWeb;
      _address.text = project.ownerAddress;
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
    setState(() => _uploadingOwner = true);
    try {
      await Api.uploadProjectLogo(user: session.id, owner: true, data: data);
      final project = await Api.project();
      if (!mounted) return;
      setState(() {
        _project = project;
        _uploadingOwner = false;
      });
      showAppSnack(context, 'Logo organisasi berjaya dimuat naik.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploadingOwner = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingOwner = false);
      showAppSnack(
        context,
        'Logo gagal dimuat naik. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Future<void> _save() async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    if (_name.text.trim().isEmpty ||
        _tel.text.trim().isEmpty ||
        _address.text.trim().isEmpty ||
        !_email.text.contains('@')) {
      showAppSnack(
        context,
        'Sila lengkapkan nama, telefon, e-mel dan alamat organisasi.',
        error: true,
      );
      return;
    }
    final formKey = GlobalKey<_PasswordActionFormState>();
    final saved = await showAppDialog<bool>(
      context,
      title: 'Simpan Maklumat Organisasi',
      subtitle: _name.text.trim(),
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
        note: 'Pengesahan kata laluan diperlukan untuk menyimpan perubahan.',
        action: (password) async {
          final updated = await Api.updateProjectOwner(
            user: session.id,
            password: password,
            ownerName: _name.text.trim(),
            ownerRefNo: _ref.text.trim(),
            ownerTel: _tel.text.trim(),
            ownerEmail: _email.text.trim(),
            ownerWeb: _web.text.trim(),
            ownerAddress: _address.text.trim(),
          );
          if (!mounted) return;
          _fill(updated);
        },
      ),
    );
    if (saved == true && mounted) {
      showAppSnack(context, 'Maklumat organisasi berjaya disimpan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Sistem · Organisasi',
          title: 'Organisasi',
          subtitle: 'Maklumat organisasi yang dipaparkan di seluruh portal. Menyimpan perubahan memerlukan kata laluan akaun anda.',
          actions: [
            PrimaryButton(
              label: 'Simpan',
              icon: Icons.check_rounded,
              busy: _loading,
              onTap: _loading ? null : _save,
            ),
          ],
        ),
        const SizedBox(height: 22),
        if (_project != null) ...[
          SectionCard(
            title: 'Logo',
            child: _LogoTile(
              label: 'LOGO ORGANISASI',
              note: 'Logo rasmi organisasi untuk paparan portal.',
              url: _project!.ownerLogo.isEmpty
                  ? null
                  : Api.projectLogoUrl(
                      owner: true,
                      version: _project!.ownerLogo,
                    ),
              icon: Icons.apartment_rounded,
              busy: _uploadingOwner,
              onUpload: _pickLogo,
            ),
          ),
          const SizedBox(height: 18),
        ],
        SectionCard(
          title: 'Maklumat Organisasi',
          child: _loading
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 44),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  ),
                )
              : _error
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Text(
                        'Gagal memuatkan maklumat organisasi.',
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
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final narrow = constraints.maxWidth < 720;
                    const gap = SizedBox(height: 14);
                    final nameField = AppTextField(
                      label: 'Nama organisasi',
                      controller: _name,
                    );
                    final refField = AppTextField(
                      label: 'No. pendaftaran',
                      controller: _ref,
                    );
                    final telField = AppTextField(
                      label: 'No. telefon',
                      hint: '+60362421511',
                      controller: _tel,
                      keyboardType: TextInputType.phone,
                    );
                    final emailField = AppTextField(
                      label: 'E-mel rasmi',
                      hint: 'sekretariat@amanah.org.my',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                    );
                    final webField = AppTextField(
                      label: 'Laman web',
                      hint: 'myamanah.my',
                      controller: _web,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (narrow) ...[
                          nameField,
                          gap,
                          refField,
                        ] else
                          Row(
                            children: [
                              Expanded(flex: 6, child: nameField),
                              const SizedBox(width: 12),
                              Expanded(flex: 6, child: refField),
                            ],
                          ),
                        gap,
                        if (narrow) ...[
                          telField,
                          gap,
                          emailField,
                          gap,
                          webField,
                        ] else
                          Row(
                            children: [
                              Expanded(flex: 4, child: telField),
                              const SizedBox(width: 12),
                              Expanded(flex: 4, child: emailField),
                              const SizedBox(width: 12),
                              Expanded(flex: 4, child: webField),
                            ],
                          ),
                        gap,
                        AppTextField(
                          label: 'Alamat berdaftar',
                          controller: _address,
                          maxLines: 3,
                        ),
                        gap,
                        Text(
                          _project == null || _project!.name.isEmpty
                              ? ''
                              : 'Projek: ${_project!.name} · ${_project!.iso}',
                          style: T.bodySm.copyWith(
                            fontSize: 10,
                            color: AppColors.faint,
                          ),
                        ),
                      ],
                    );
                  },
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
