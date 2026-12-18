import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/member_avatar.dart';

const _roleLabels = {
  'ADMIN': 'PENTADBIR',
  'MANAGER': 'PENGURUS',
  'STAFF': 'KAKITANGAN',
};

const _roleTones = {
  'ADMIN': StatusTone.brand,
  'MANAGER': StatusTone.info,
  'STAFF': StatusTone.violet,
};

class PenggunaPage extends StatefulWidget {
  const PenggunaPage({super.key});

  @override
  State<PenggunaPage> createState() => _PenggunaPageState();
}

class _PenggunaPageState extends State<PenggunaPage> {
  final _searchCtrl = TextEditingController();
  List<LiveUser> _users = const [];
  bool _loading = true;
  bool _error = false;
  String _selected = 'SEMUA';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final users = await Api.users(team: true);
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  List<LiveUser> get _filtered {
    final q = _query.trim().toLowerCase();
    return _users.where((u) {
      if (_selected != 'SEMUA' && u.type != _selected) return false;
      if (q.isEmpty) return true;
      return u.name.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.tel.toLowerCase().contains(q);
    }).toList();
  }

  int _countOf(String type) => _users.where((u) => u.type == type).length;

  Future<void> _resetPassword(LiveUser u) async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    var emailSent = false;
    var email = u.email;
    var fallbackPassword = '';
    final formKey = GlobalKey<_PasswordActionFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Set Semula Kata Laluan',
      subtitle: '${u.name} · ${u.email}',
      width: 460,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Set Semula',
          icon: Icons.lock_reset_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PasswordActionForm(
        key: formKey,
        note: 'Kata laluan baharu akan dijana secara automatik, dihantar ke e-mel pengguna dan dimaklumkan melalui notifikasi. Kata laluan lama tidak lagi sah.',
        action: (password) async {
          final result = await Api.resetUserPassword(
            user: session.id,
            target: u.id,
            password: password,
          );
          emailSent = result.emailSent;
          email = result.email;
          fallbackPassword = result.password;
        },
      ),
    );
    if (done == true && mounted) {
      if (emailSent) {
        showAppSnack(
          context,
          'Kata laluan baharu telah dijana dan dihantar ke $email.',
        );
      } else {
        showAppSnack(
          context,
          'E-mel gagal dihantar. Kata laluan baharu: $fallbackPassword',
          error: true,
        );
      }
    }
  }

  Future<void> _openCreate() async {
    final session = AppSession.instance.user;
    if (session == null) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final formKey = GlobalKey<_RegisterUserFormState>();
    final created = await showAppDialog<LiveUser>(
      context,
      title: 'Daftar Pengguna Baharu',
      subtitle: 'Akaun pengurusan sahaja (Pentadbir, Pengurus, Kakitangan).',
      width: 560,
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Daftar Pengguna',
          icon: Icons.person_add_alt_1_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _RegisterUserForm(key: formKey, user: session.id),
    );
    if (created != null && mounted) {
      showAppSnack(context, 'Pengguna ${created.name} berjaya didaftarkan.');
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Sistem · Pengguna',
          title: 'Pengguna',
          subtitle: 'Akaun pengurusan yang boleh mengakses portal. Hanya akaun Pentadbir, Pengurus dan Kakitangan dipaparkan di sini.',
          actions: [
            PrimaryButton(
              label: 'Daftar Pengguna',
              icon: Icons.person_add_alt_1_rounded,
              busy: _loading,
              onTap: _loading ? null : _openCreate,
            ),
          ],
        ),
        const SizedBox(height: 22),
        StatGrid(
          children: [
            MiniStat(
              label: 'JUMLAH PENGGUNA',
              value: '${_users.length}',
              icon: Icons.manage_accounts_rounded,
            ),
            MiniStat(
              label: 'PENTADBIR',
              value: '${_countOf('ADMIN')}',
              icon: Icons.verified_user_rounded,
              tint: AppColors.brandSoft,
              iconColor: AppColors.brandDeep,
            ),
            MiniStat(
              label: 'PENGURUS',
              value: '${_countOf('MANAGER')}',
              icon: Icons.supervisor_account_rounded,
              tint: AppColors.infoSoft,
              iconColor: AppColors.info,
            ),
            MiniStat(
              label: 'KAKITANGAN',
              value: '${_countOf('STAFF')}',
              icon: Icons.badge_rounded,
              tint: AppColors.violetSoft,
              iconColor: AppColors.violet,
            ),
          ],
        ),
        const SizedBox(height: 22),
        SectionCard(
          title: 'Senarai Pengguna',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final pills = FilterPills(
                    options: const ['SEMUA', 'ADMIN', 'MANAGER', 'STAFF'],
                    selected: _selected,
                    counts: {
                      'SEMUA': _users.length,
                      'ADMIN': _countOf('ADMIN'),
                      'MANAGER': _countOf('MANAGER'),
                      'STAFF': _countOf('STAFF'),
                    },
                    onSelected: (option) => setState(() => _selected = option),
                  );
                  final search = SearchBox(
                    hint: 'Cari nama, e-mel atau telefon',
                    controller: _searchCtrl,
                    width: constraints.maxWidth < 700
                        ? constraints.maxWidth
                        : 280,
                    onChanged: (value) => setState(() => _query = value),
                  );
                  if (constraints.maxWidth < 700) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [pills, const SizedBox(height: 10), search],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: pills),
                      const SizedBox(width: 12),
                      search,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 44),
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  ),
                )
              else if (_error)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      Text(
                        'Gagal memuatkan senarai pengguna.',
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
              else if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'Tiada pengguna sepadan dengan carian.',
                    textAlign: TextAlign.center,
                    style: T.bodySm.copyWith(
                      fontSize: 12,
                      color: AppColors.faint,
                    ),
                  ),
                )
              else
                SimpleTable(
                  minWidth: 820,
                  columns: const [
                    TableCol('PENGGUNA', flex: 4),
                    TableCol('E-MEL', flex: 3),
                    TableCol('TELEFON', flex: 2),
                    TableCol('PERANAN', flex: 2),
                    TableCol('STATUS', flex: 2),
                    TableCol('', flex: 1, align: TextAlign.right),
                  ],
                  rows: [
                    for (final u in filtered)
                      [
                        Row(
                          children: [
                            MemberAvatar(
                              name: u.name,
                              size: 34,
                              photoUrl:
                                  avatarPhotoUrl(u.avatar) ??
                                  facePhotoUrl(u.id, u.faceRegisteredAt),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: T.label.copyWith(
                                      fontSize: 11.5,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  Text(
                                    u.refNo,
                                    style: T.bodySm.copyWith(
                                      fontSize: 9.5,
                                      color: AppColors.faint,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Text(
                          u.email,
                          style: T.bodySm.copyWith(
                            fontSize: 11,
                            color: AppColors.inkSoft,
                          ),
                        ),
                        Text(
                          u.tel,
                          style: T.bodySm.copyWith(
                            fontSize: 11,
                            color: AppColors.inkSoft,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: StatusChip(
                            label: _roleLabels[u.type] ?? u.type,
                            tone: _roleTones[u.type] ?? StatusTone.neutral,
                            showDot: false,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: StatusChip(
                            label: u.status == 'ACTIVE'
                                ? 'Aktif'
                                : u.statusLabel,
                            tone: u.status == 'ACTIVE'
                                ? StatusTone.success
                                : StatusTone.neutral,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: IconButton(
                            tooltip: 'Set semula kata laluan',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _resetPassword(u),
                            icon: const Icon(
                              Icons.lock_reset_rounded,
                              size: 18,
                              color: AppColors.inkSoft,
                            ),
                          ),
                        ),
                      ],
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RegisterUserForm extends StatefulWidget {
  const _RegisterUserForm({super.key, required this.user});

  final int user;

  @override
  State<_RegisterUserForm> createState() => _RegisterUserFormState();
}

class _RegisterUserFormState extends State<_RegisterUserForm> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _tel = TextEditingController();
  final _password = TextEditingController();
  String _type = 'STAFF';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _tel.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      final created = await Api.createUser(
        user: widget.user,
        name: _name.text.trim().toUpperCase(),
        email: _email.text.trim(),
        tel: _tel.text.trim(),
        type: _type,
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.errors.isEmpty ? error.message : null;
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
          label: 'Nama penuh',
          hint: 'Contoh: AHMAD FAIZAL BIN OSMAN',
          controller: _name,
          inputFormatters: const [UpperCaseTextFormatter()],
          errorText: _errors['name'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'E-mel',
          hint: 'nama@amanah.org.my',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          errorText: _errors['email'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: AppTextField(
                label: 'No. telefon',
                hint: '+60123456789',
                controller: _tel,
                keyboardType: TextInputType.phone,
                errorText: _errors['tel'],
                onChanged: (_) {
                  if (_errors.isNotEmpty) setState(() => _errors = const {});
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Peranan',
                    style: T.label.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 7),
                  AppDropdown(
                    value: _type,
                    width: double.infinity,
                    items: const ['ADMIN', 'MANAGER', 'STAFF'],
                    onChanged: (value) {
                      if (value != null) setState(() => _type = value);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Kata laluan',
          hint: 'Minimum 6 aksara',
          controller: _password,
          obscure: true,
          errorText: _errors['password'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
          onFieldSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 12),
        Text(
          'Pengguna akan ditetapkan sebagai AKTIF serta-merta dan boleh log masuk menggunakan e-mel serta kata laluan ini.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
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
