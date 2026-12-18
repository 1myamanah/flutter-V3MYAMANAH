import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/mock_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/file_download.dart';
import '../../utils/member_profile_pdf.dart';
import '../../utils/phone.dart';
import '../../utils/web_compat.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/common.dart';
import '../../widgets/member_avatar.dart';
import 'activity_edit_page.dart';

const _levels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];
const _kegiatanTabs = ['Aktiviti', 'Mesyuarat', 'Aduan Dicipta'];

class MemberDetailPage extends StatefulWidget {
  const MemberDetailPage({
    super.key,
    required this.member,
    this.embedded = false,
    this.profileMode = false,
    this.onClose,
    this.onUpdated,
    this.onDeleted,
  });

  final Member member;
  final bool embedded;
  final bool profileMode;
  final VoidCallback? onClose;
  final VoidCallback? onUpdated;
  final VoidCallback? onDeleted;

  @override
  State<MemberDetailPage> createState() => _MemberDetailPageState();
}

class _MemberDetailPageState extends State<MemberDetailPage> {
  late Member _current = widget.member;
  late final TextEditingController _name = TextEditingController(
    text: widget.member.name,
  );
  late final TextEditingController _mykad = TextEditingController(
    text: widget.member.ic.replaceAll(RegExp(r'\D'), ''),
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.member.email,
  );
  late final TextEditingController _tel = TextEditingController(
    text: formatNationalPhone(widget.member.phone),
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.member.address,
  );

  Map<String, String> _errors = const {};
  String _tab = _kegiatanTabs.first;
  int _stateId = 0;
  late String _avatarUrl = widget.member.photoUrl ?? '';
  bool _avatarBusy = false;
  bool _pdfBusy = false;

  bool _extrasLoading = false;
  String? _extrasError;
  List<ActivityInfo> _activities = const [];
  List<AduanInfo> _aduan = const [];
  List<UserFee> _fees = const [];
  List<StateInfo> _states = const [];
  Map<String, LokalitiInfo> _chain = const {};
  int _ownLokalitiId = 0;
  Map<int, String> _rolesByLokaliti = const {};
  List<LokalitiMembership> _memberships = const [];
  Set<String> _mesyuaratTypeIds = const {};

  bool get _live => AppSession.instance.isLive && widget.member.id > 0;

  @override
  void initState() {
    super.initState();
    _stateId = widget.member.stateId;
    if (_live) {
      _loadExtras();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _mykad.dispose();
    _email.dispose();
    _tel.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _loadExtras() async {
    setState(() {
      _extrasLoading = true;
      _extrasError = null;
    });
    try {
      final activities = await Api.activities(user: widget.member.id);
      final aduans = await Api.complaints(user: widget.member.id);
      final fees = await Api.userFees(user: widget.member.id);
      final lokaliti = await Api.lokaliti();
      final states = await Api.states();
      final activityTypes = await Api.activityTypes();
      Map<int, String> roles = const {};
      List<LokalitiMembership> memberships = const [];
      try {
        final profile = await Api.profileLokaliti(user: widget.member.id);
        memberships = profile.lokalitis;
        roles = {for (final item in profile.lokalitis) item.id: item.roleName};
      } catch (_) {
        // Jawatan is optional; the hierarchy still renders without it.
      }
      if (!mounted) return;
      setState(() {
        _activities = activities;
        _aduan = aduans;
        _fees = fees;
        _states = states;
        _rolesByLokaliti = roles;
        _memberships = memberships;
        _chain = _buildChain(lokaliti);
        _mesyuaratTypeIds = {
          for (final type in activityTypes)
            if (type.group.toUpperCase() == 'MESYUARAT') '${type.id}',
        };
        _extrasLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _extrasLoading = false;
        _extrasError = 'Gagal memuatkan data ahli.';
      });
    }
  }

  Map<String, LokalitiInfo> _buildChain(List<LokalitiInfo> all) {
    final byId = {for (final row in all) row.id: row};
    LokalitiInfo? node;
    // Deepest membership wins so every level, and its Jawatan, is represented.
    var bestDepth = -1;
    for (final id in _rolesByLokaliti.keys) {
      final candidate = byId[id];
      if (candidate == null) continue;
      var depth = 0;
      LokalitiInfo? cursor = candidate;
      for (var guard = 0; cursor != null && guard < 16; guard++) {
        depth++;
        cursor = cursor.parentId > 0 ? byId[cursor.parentId] : null;
      }
      if (depth > bestDepth) {
        bestDepth = depth;
        node = candidate;
      }
    }
    if (node == null) {
      final target = widget.member.locality.trim().toLowerCase();
      if (target.isEmpty) return const {};
      for (final row in all) {
        if (row.name.toLowerCase() == target ||
            row.shortName.toLowerCase() == target) {
          node = row;
          break;
        }
      }
    }
    _ownLokalitiId = node?.id ?? 0;
    final chain = <String, LokalitiInfo>{};
    LokalitiInfo? cursor = node;
    for (var guard = 0; cursor != null && guard < 16; guard++) {
      chain.putIfAbsent(cursor.typeName.toUpperCase(), () => cursor!);
      cursor = cursor.parentId > 0 ? byId[cursor.parentId] : null;
    }
    return chain;
  }

  List<ActivityInfo> get _attendedLive =>
      _activities.where((activity) => activity.attended).toList();

  List<ActivityInfo> get _mesyuaratLive => _attendedLive
      .where((activity) => _mesyuaratTypeIds.contains(activity.type))
      .toList();

  List<ActivityInfo> get _activitiesLive => _attendedLive
      .where((activity) => !_mesyuaratTypeIds.contains(activity.type))
      .toList();

  bool _isDemoMesyuarat(Activity activity) =>
      activity.title.toLowerCase().contains('mesyuarat') ||
      activity.type.toLowerCase().contains('mesyuarat');

  List<Activity> get _demoActivities =>
      activities.where((activity) => !_isDemoMesyuarat(activity)).toList();

  List<Activity> get _demoMesyuarat =>
      activities.where(_isDemoMesyuarat).toList();

  // ---------------------------------------------------------------------------
  // Derived figures
  // ---------------------------------------------------------------------------

  List<Complaint> get _demoAduan =>
      complaints.where((c) => c.complainant == widget.member.name).toList();

  List<Payment> get _demoPayments =>
      payments.where((p) => p.member == widget.member.name).toList();

  double get _outstanding {
    if (!_live) return _current.feeStatus == 'Dibayar' ? 0 : 60;
    return _fees
        .where((f) => f.status == 'WAITING')
        .fold<double>(0, (sum, f) => sum + f.rm);
  }

  double get _paidTotal {
    if (!_live) {
      return _demoPayments
          .where((p) => p.status == 'Dibayar')
          .fold<double>(0, (sum, p) => sum + p.amount);
    }
    return _fees
        .where((f) => f.status == 'PAID')
        .fold<double>(0, (sum, f) => sum + f.rm);
  }

  int get _aduanCount => _live ? _aduan.length : _demoAduan.length;

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _profileHeader(context),
        const SizedBox(height: 20),
        ResponsiveSplit(
          breakpoint: 900,
          firstFlex: 6,
          secondFlex: 4,
          first: _infoCard(),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _hierarchyCard(),
              const SizedBox(height: 16),
              _paymentCard(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _kegiatanCard(),
      ],
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          _topBar(context),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                Breakpoints.mobile(context) ? 16 : 30,
                24,
                Breakpoints.mobile(context) ? 16 : 30,
                40,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: content,
                ),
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
      padding: EdgeInsets.symmetric(
        horizontal: Breakpoints.mobile(context) ? 12 : 22,
      ),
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
          Text(
            'PROFIL AHLI',
            style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
          ),
          const Spacer(),
          if (!Breakpoints.mobile(context))
            GhostButton(
              label: 'Kembali ke senarai',
              icon: Icons.arrow_back_rounded,
              small: true,
              onTap: () => Navigator.of(context).maybePop(),
            ),
        ],
      ),
    );
  }

  Widget _profileHeader(BuildContext context) {
    final joinedLabel = _current.joined.isEmpty
        ? _current.status
        : 'Ahli sejak ${_current.joined}';
    final badges = <Widget>[
      StatusChip(
        label:
            'No. Ahli ${_current.memberNo.isEmpty ? '—' : _current.memberNo}',
        tone: StatusTone.brand,
        showDot: false,
      ),
      StatusChip(
        label: _current.typeLabel.isEmpty ? 'Ahli' : _current.typeLabel,
        tone: StatusTone.info,
        showDot: false,
      ),
      if (_current.role.isNotEmpty)
        StatusChip(
          label: _current.role,
          tone: StatusTone.violet,
          showDot: false,
        ),
      if (_current.ic.isNotEmpty)
        StatusChip(label: _current.ic, showDot: false),
      if (joinedLabel.isNotEmpty)
        StatusChip(label: joinedLabel, showDot: false),
    ];

    final icons = <Widget>[
      if (widget.embedded && widget.onClose != null)
        _iconAction(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Kembali',
          onTap: widget.onClose,
        ),
      _iconAction(
        icon: Icons.chat_outlined,
        tooltip: 'WhatsApp',
        onTap: _openWhatsApp,
      ),
      _iconAction(
        icon: Icons.mail_outline_rounded,
        tooltip: 'E-mel',
        onTap: _openEmailDialog,
      ),
      _iconAction(
        icon: Icons.save_rounded,
        tooltip: 'Simpan',
        filled: true,
        onTap: _save,
      ),
      if (!widget.profileMode) ...[
        _iconAction(
          icon: Icons.delete_outline_rounded,
          tooltip: 'Hapus',
          color: AppColors.danger,
          onTap: _delete,
        ),
        _iconAction(
          icon: Icons.swap_horiz_rounded,
          tooltip: 'Mohon Tukar Pertubuhan',
          color: AppColors.info,
          onTap: _applyTransfer,
        ),
        _iconAction(
          icon: Icons.person_off_outlined,
          tooltip: 'Mohon Berhenti Keahlian',
          color: AppColors.yellow,
          onTap: _applyBerhenti,
        ),
        _iconAction(
          icon: Icons.picture_as_pdf_outlined,
          tooltip: 'Muat turun PDF',
          busy: _pdfBusy,
          onTap: _pdfBusy ? null : _downloadProfilePdf,
        ),
      ],
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _avatarButton(),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.profileMode
                    ? 'SYSTEM · PROFIL PENGGUNA'
                    : 'KEAHLIAN · PROFIL AHLI',
                style: T.micro,
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      _current.name,
                      style: T.h1.copyWith(fontSize: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: icons),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 7, runSpacing: 7, children: badges),
            ],
          ),
        ),
      ],
    );
  }

  Widget _iconAction({
    required IconData icon,
    required String tooltip,
    VoidCallback? onTap,
    bool filled = false,
    bool danger = false,
    Color? color,
    bool busy = false,
  }) {
    final radius = BorderRadius.circular(10);
    final accent = color ?? (danger ? AppColors.danger : null);
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: onTap == null && !busy
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Material(
            color: filled ? AppColors.brand : Colors.white,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              onTap: busy ? null : onTap,
              child: Container(
                decoration: filled
                    ? null
                    : BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(
                          color: accent != null
                              ? accent.withValues(alpha: 0.35)
                              : AppColors.line,
                        ),
                      ),
                alignment: Alignment.center,
                child: busy
                    ? const SizedBox(
                        width: 15,
                        height: 15,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(
                        icon,
                        size: 16,
                        color: filled
                            ? Colors.white
                            : (accent ?? AppColors.inkSoft),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openWhatsApp() {
    final digits = nationalPhoneDigits(_current.phone);
    if (digits.isEmpty) {
      showAppSnack(
        context,
        'Ahli tiada nombor telefon untuk WhatsApp.',
        error: true,
      );
      return;
    }
    openExternal('https://wa.me/60$digits');
  }

  Widget _avatarButton() {
    return GestureDetector(
      onTap: _avatarBusy ? null : _pickAvatar,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          MemberAvatar(
            name: _current.name,
            size: 76,
            photoUrl: _avatarUrl.isEmpty ? null : _avatarUrl,
          ),
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                color: AppColors.brand,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: _avatarBusy
                  ? const Padding(
                      padding: EdgeInsets.all(5),
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.photo_camera_rounded,
                      size: 13,
                      color: Colors.white,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickAvatar() async {
    if (!_live) {
      showAppSnack(context, 'Mod demo: avatar tidak disimpan ke pelayan.');
      return;
    }
    final picked = await pickFileData(
      accept: 'image/jpeg,image/png,image/webp',
      maxBytes: 3 * 1024 * 1024,
    );
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz imej avatar melebihi 3MB.', error: true);
      return;
    }
    final data = picked.file?.dataUrl;
    if (data == null || data.isEmpty) return;
    _uploadAvatar(data);
  }

  Future<void> _uploadAvatar(String data) async {
    final actor = AppSession.instance.user?.id ?? 0;
    if (actor <= 0) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    setState(() => _avatarBusy = true);
    try {
      final file = await Api.uploadUserAvatar(
        user: actor,
        id: _current.id,
        data: data,
      );
      if (!mounted) return;
      setState(() => _avatarUrl = avatarPhotoUrl(file) ?? '');
      widget.onUpdated?.call();
      showAppSnack(context, 'Avatar ahli dikemas kini.');
    } catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          error is ApiException
              ? error.message
              : 'Avatar gagal dimuat naik. Sila cuba lagi.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  Future<void> _downloadProfilePdf() async {
    if (_pdfBusy) return;
    if (!_live) {
      showAppSnack(context, 'Mod demo: PDF profil tidak dijana.');
      return;
    }
    setState(() => _pdfBusy = true);
    try {
      final project = AppSession.instance.project ?? await Api.project();
      var stateName = _current.state;
      for (final state in _states) {
        if (state.id == _current.stateId) {
          stateName = state.label;
          break;
        }
      }
      final roles = <String, String>{};
      for (final level in _levels) {
        final lok = _chain[level];
        final role = lok == null ? '' : (_rolesByLokaliti[lok.id] ?? '');
        if (role.isNotEmpty) roles[level] = role;
      }
      final bytes = await buildMemberProfilePdf(
        project: project,
        member: _current,
        chain: _chain,
        fees: _fees,
        activities: _activitiesLive,
        mesyuarat: _mesyuaratLive,
        aduan: _aduan,
        stateName: stateName,
        roles: roles,
        avatarUrl: _avatarUrl,
      );
      String clean(String value) =>
          value.trim().replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');
      final filename = [
        clean(_current.name),
        clean(_current.ic),
        clean(_current.memberNo),
      ].where((part) => part.isNotEmpty).join('_');
      await downloadBytes(
        bytes,
        '${filename.isEmpty ? 'profil-ahli' : filename}.pdf',
        type: 'application/pdf',
      );
      if (mounted) {
        showAppSnack(context, 'Profil ahli dimuat turun sebagai PDF.');
      }
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Profil PDF gagal dijana. Sila cuba lagi.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _pdfBusy = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Maklumat Ahli
  // ---------------------------------------------------------------------------

  Widget _infoCard() {
    return SectionCard(
      title: 'Maklumat Ahli',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Nama penuh',
            hint: 'Nama penuh ahli',
            controller: _name,
            inputFormatters: const [UpperCaseTextFormatter()],
            errorText: _errors['name'],
            onChanged: (_) {
              if (_errors.containsKey('name')) {
                setState(() => _errors = Map.of(_errors)..remove('name'));
              }
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final mykad = AppTextField(
                label: 'No. Kad Pengenalan',
                hint: '12 digit tanpa -',
                controller: _mykad,
                keyboardType: TextInputType.number,
                errorText: _errors['mykad'],
                onChanged: (_) {
                  if (_errors.containsKey('mykad')) {
                    setState(() => _errors = Map.of(_errors)..remove('mykad'));
                  }
                },
              );
              final negeri = SearchPickerField(
                label: 'Negeri',
                hint: 'Pilih negeri',
                searchHint: 'Cari negeri...',
                value: _stateId > 0 ? '$_stateId' : null,
                errorText: _errors['state'],
                options: [
                  for (final item in _states)
                    PickerOption(
                      value: '${item.id}',
                      label: item.label,
                      detail: item.code,
                    ),
                ],
                onChanged: (value) {
                  final id = int.tryParse(value ?? '') ?? 0;
                  setState(() {
                    _stateId = id;
                    _errors = Map.of(_errors)..remove('state');
                  });
                },
              );
              if (constraints.maxWidth < 460) {
                return Column(
                  children: [mykad, const SizedBox(height: 14), negeri],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: mykad),
                  const SizedBox(width: 12),
                  Expanded(child: negeri),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final tel = PhoneTextField(
                label: 'No. telefon',
                controller: _tel,
                errorText: _errors['tel'],
                onChanged: (_) {
                  if (_errors.containsKey('tel')) {
                    setState(() => _errors = Map.of(_errors)..remove('tel'));
                  }
                },
              );
              final email = AppTextField(
                label: 'E-mel',
                hint: 'youremail@gmail.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                errorText: _errors['email'],
                onChanged: (_) {
                  if (_errors.containsKey('email')) {
                    setState(() => _errors = Map.of(_errors)..remove('email'));
                  }
                },
              );
              if (constraints.maxWidth < 460) {
                return Column(
                  children: [tel, const SizedBox(height: 14), email],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: tel),
                  const SizedBox(width: 12),
                  Expanded(child: email),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Alamat',
            hint: 'Alamat surat-menyurat ahli',
            controller: _address,
            maxLines: 2,
            errorText: _errors['address'],
            onChanged: (_) {
              if (_errors.containsKey('address')) {
                setState(() => _errors = Map.of(_errors)..remove('address'));
              }
            },
          ),
          const SizedBox(height: 14),
          const InfoBanner(
            text:
                'Kemas kini maklumat dengan butang Simpan di atas. '
                'Pengesahan kata laluan diperlukan untuk menyimpan perubahan.',
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Kegiatan Ahli (col12)
  // ---------------------------------------------------------------------------

  Widget _kegiatanCard() {
    final activityCount = _live
        ? _activitiesLive.length
        : _demoActivities.length;
    final mesyuaratCount = _live
        ? _mesyuaratLive.length
        : _demoMesyuarat.length;
    return SectionCard(
      title: 'Kegiatan Ahli',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _kegiatanTab('Aktiviti', 'Aktiviti', activityCount),
              _kegiatanTab('Mesyuarat', 'Mesyuarat', mesyuaratCount),
              _kegiatanTab('Aduan Dicipta', 'Aduan', _aduanCount),
            ],
          ),
          const SizedBox(height: 16),
          if (_live && _extrasLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.brand,
                  ),
                ),
              ),
            )
          else if (_extrasError != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InfoBanner(text: _extrasError!),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GhostButton(
                    label: 'Cuba Semula',
                    icon: Icons.refresh_rounded,
                    small: true,
                    onTap: _loadExtras,
                  ),
                ),
              ],
            )
          else if (_tab == 'Aktiviti')
            _activityTable(
              liveItems: _activitiesLive,
              demoItems: _demoActivities,
              emptyText: 'Tiada aktiviti dihadiri oleh ahli ini.',
            )
          else if (_tab == 'Mesyuarat')
            _activityTable(
              liveItems: _mesyuaratLive,
              demoItems: _demoMesyuarat,
              emptyText: 'Tiada mesyuarat dihadiri oleh ahli ini.',
            )
          else
            _aduanTab(),
        ],
      ),
    );
  }

  Widget _kegiatanTab(String key, String label, int count) {
    final active = _tab == key;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() => _tab = key);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.brand : AppColors.bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? AppColors.brand : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: T.label.copyWith(
                fontSize: 11.5,
                color: active ? Colors.white : AppColors.inkSoft,
              ),
            ),
            const SizedBox(width: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: active
                    ? Colors.white.withValues(alpha: 0.22)
                    : (count == 0
                          ? Colors.transparent
                          : AppColors.brand.withValues(alpha: 0.12)),
                borderRadius: BorderRadius.circular(99),
                border: !active && count == 0
                    ? Border.all(color: AppColors.line)
                    : null,
              ),
              child: Text(
                '$count',
                style: T.label.copyWith(
                  fontSize: 10,
                  color: active
                      ? Colors.white
                      : (count == 0 ? AppColors.faint : AppColors.brand),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _activityTable({
    required List<ActivityInfo> liveItems,
    required List<Activity> demoItems,
    required String emptyText,
  }) {
    if (_live) {
      if (liveItems.isEmpty) return _emptyRow(emptyText);
      return SimpleTable(
        columns: [
          const TableCol('Rujukan', flex: 2),
          const TableCol('Aktiviti', flex: 4),
          const TableCol('Pertubuhan', flex: 3),
          const TableCol('Tarikh', flex: 2),
          const TableCol('Hadir', flex: 1, align: TextAlign.right),
        ],
        rows: [for (final activity in liveItems) _activityRow(activity)],
      );
    }
    if (demoItems.isEmpty) return _emptyRow(emptyText);
    return SimpleTable(
      columns: [
        const TableCol('Rujukan', flex: 2),
        const TableCol('Aktiviti', flex: 4),
        const TableCol('Pertubuhan', flex: 3),
        const TableCol('Tarikh', flex: 2),
        const TableCol('Hadir', flex: 1, align: TextAlign.right),
      ],
      rows: [
        for (final activity in demoItems)
          [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  activity.ref,
                  style: T.label.copyWith(
                    fontSize: 11.5,
                    color: AppColors.info,
                    decoration: TextDecoration.underline,
                    decorationColor: AppColors.info,
                  ),
                ),
                const SizedBox(height: 6),
                StatusChip(label: activity.status, showDot: false),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(
                    fontSize: 12.5,
                    color: AppColors.ink,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  activity.type,
                  style: T.bodySm.copyWith(
                    fontSize: 9.5,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
            Text(
              activity.location.isEmpty ? '—' : activity.location,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.inkSoft,
              ),
            ),
            Text(
              activity.date,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.inkSoft,
                height: 1.4,
              ),
            ),
            Text(
              '—',
              style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
            ),
          ],
      ],
    );
  }

  Future<void> _openActivityDetail(ActivityInfo activity) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ActivityEditPage(activity: activity)),
    );
    if (changed == true && mounted) _loadExtras();
  }

  List<Widget> _activityRow(ActivityInfo activity) {
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _openActivityDetail(activity),
            borderRadius: BorderRadius.circular(6),
            child: Text(
              activity.refNo,
              style: T.label.copyWith(
                fontSize: 11.5,
                color: AppColors.info,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.info,
              ),
            ),
          ),
          const SizedBox(height: 6),
          ActivityStatusChip(status: activity.status),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            activity.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.label.copyWith(
              fontSize: 12.5,
              color: AppColors.ink,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            activity.typeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.bodySm.copyWith(fontSize: 9.5, color: AppColors.faint),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            activity.lokalitiName.isEmpty ? '—' : activity.lokalitiName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.inkSoft),
          ),
          if (activity.lokalitiType.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              activity.lokalitiType,
              style: T.bodySm.copyWith(fontSize: 9.5, color: AppColors.faint),
            ),
          ],
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            activity.startScheduleLabel,
            style: T.bodySm.copyWith(
              fontSize: 11.5,
              color: AppColors.inkSoft,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            activity.endScheduleLabel,
            style: T.bodySm.copyWith(
              fontSize: 11,
              color: AppColors.faint,
              height: 1.4,
            ),
          ),
        ],
      ),
      Text(
        '${activity.hadir}',
        style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
      ),
    ];
  }

  Widget _aduanTab() {
    const columns = [
      TableCol('Rujukan', flex: 3),
      TableCol('Aduan', flex: 4),
      TableCol('Tarikh', flex: 2),
      TableCol('Keutamaan', flex: 2),
      TableCol('PIC', flex: 3),
      TableCol('Status', flex: 2, align: TextAlign.right),
    ];
    if (_live) {
      if (_aduan.isEmpty) {
        return _emptyRow('Tiada aduan dicipta oleh ahli ini.');
      }
      return SimpleTable(
        columns: columns,
        rows: [
          for (final a in _aduan)
            _aduanTableRow(
              refNo: a.refNo,
              typeLabel: a.typeLabel,
              date: a.dateLabel,
              status: a.statusLabel,
              title: a.title,
              pic: a.officer,
              urgency: a.urgencyLabel,
              onTap: () => _openAduanDetail(
                refNo: a.refNo,
                typeLabel: a.typeLabel,
                date: a.dateLabel,
                status: a.statusLabel,
                title: a.title,
                pic: a.officer,
                complainant: a.complainant,
                urgency: a.urgencyLabel,
                note: a.note,
              ),
            ),
        ],
      );
    }
    final rows = _demoAduan;
    if (rows.isEmpty) return _emptyRow('Tiada aduan dicipta oleh ahli ini.');
    return SimpleTable(
      columns: columns,
      rows: [
        for (final c in rows)
          _aduanTableRow(
            refNo: c.ref,
            typeLabel: c.type,
            date: c.date,
            status: c.status,
            title: c.title,
            pic: c.officer,
            urgency: c.priority,
            onTap: () => _openAduanDetail(
              refNo: c.ref,
              typeLabel: c.type,
              date: c.date,
              status: c.status,
              title: c.title,
              pic: c.officer,
              complainant: c.complainant,
              urgency: c.priority,
            ),
          ),
      ],
    );
  }

  List<Widget> _aduanTableRow({
    required String refNo,
    required String typeLabel,
    required String date,
    required String status,
    required String title,
    required String pic,
    required String urgency,
    VoidCallback? onTap,
  }) {
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: Text(
              refNo,
              style: T.label.copyWith(
                fontSize: 11.5,
                color: AppColors.info,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.info,
              ),
            ),
          ),
          if (typeLabel.isNotEmpty) ...[
            const SizedBox(height: 6),
            StatusChip(
              label: typeLabel,
              tone: StatusTone.violet,
              showDot: false,
            ),
          ],
        ],
      ),
      Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: T.label.copyWith(
          fontSize: 12.5,
          color: AppColors.ink,
          height: 1.35,
        ),
      ),
      Text(
        date,
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.inkSoft),
      ),
      StatusChip(label: urgency, showDot: false),
      Text(
        pic.isEmpty ? '—' : pic,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.inkSoft),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: StatusChip(label: status, showDot: false),
      ),
    ];
  }

  Future<void> _openAduanDetail({
    required String refNo,
    required String typeLabel,
    required String date,
    required String status,
    required String title,
    required String pic,
    required String complainant,
    required String urgency,
    String note = '',
  }) {
    return showAppDialog<void>(
      context,
      title: title,
      subtitle: '$refNo · $date',
      width: 560,
      actions: [
        PrimaryButton(label: 'Tutup', onTap: () => Navigator.of(context).pop()),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                KeyValue(
                  label: 'Pengadu',
                  value: complainant.isEmpty ? '—' : complainant,
                ),
                KeyValue(
                  label: 'Pegawai bertugas',
                  value: pic.isEmpty ? 'Belum ditugaskan' : pic,
                ),
                KeyValue(
                  label: 'Kategori',
                  value: typeLabel,
                  trailing: StatusChip(
                    label: typeLabel,
                    tone: StatusTone.violet,
                    showDot: false,
                  ),
                ),
                KeyValue(
                  label: 'Keutamaan',
                  value: urgency,
                  trailing: StatusChip(label: urgency, showDot: false),
                ),
                KeyValue(
                  label: 'Status',
                  value: status,
                  trailing: StatusChip(label: status, showDot: false),
                ),
              ],
            ),
          ),
          if (note.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('BUTIRAN ADUAN', style: T.micro.copyWith(fontSize: 9)),
            const SizedBox(height: 8),
            Text(
              note.trim(),
              style: T.body.copyWith(
                fontSize: 12.5,
                height: 1.7,
                color: AppColors.inkSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _emptyRow(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Text(
        message,
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Hierarki Pertubuhan Ahli
  // ---------------------------------------------------------------------------

  Widget _hierarchyCard() {
    final lok = _chain[_levels.last] ?? _chain['KAWASAN'];
    return SectionCard(
      title: 'Hierarki Pertubuhan Ahli',
      trailing: lok == null
          ? null
          : Text(
              lok.shortName,
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
      child: _live && _extrasLoading
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppColors.brand,
                  ),
                ),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _levels.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _hierarchyRow(_levels[i], _chain[_levels[i]]),
                ],
                if (_chain.isEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Hierarki pertubuhan ahli tidak ditemui dalam rekod pertubuhan.',
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.faint,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _hierarchyRow(String level, LokalitiInfo? item) {
    final isOwn = item != null && item.id == _ownLokalitiId;
    final role = item == null ? '' : (_rolesByLokaliti[item.id] ?? '').trim();
    final showRole = role.isNotEmpty && role.toUpperCase() != 'AHLI';
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            item == null
                ? Icons.radio_button_unchecked_rounded
                : (isOwn
                      ? Icons.place_rounded
                      : Icons.subdirectory_arrow_right_rounded),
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
                  item?.shortName ?? 'Tidak direkodkan',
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
                if (showRole) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Jawatan: $role',
                    style: T.label.copyWith(
                      fontSize: 10,
                      color: AppColors.brandDeep,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip(label: level, tone: _levelTone(level), showDot: false),
        ],
      ),
    );
    if (!isOwn) return content;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: content,
    );
  }

  StatusTone _levelTone(String level) {
    switch (level.toUpperCase()) {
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

  // ---------------------------------------------------------------------------
  // Pembayaran Yuran
  // ---------------------------------------------------------------------------

  Widget _paymentCard() {
    final records =
        <
          ({
            String name,
            String date,
            String method,
            double rm,
            String status,
            bool waiting,
            String iso,
          })
        >[];
    if (_live) {
      for (final fee in _fees) {
        records.add((
          name: fee.feeName.isEmpty ? 'Yuran' : fee.feeName,
          date: formatApiDate(fee.date),
          method: _methodLabel(fee.method),
          rm: fee.rm,
          status: _feeStatusLabel(fee.status),
          waiting: fee.status == 'WAITING',
          iso: fee.feeIso,
        ));
      }
    } else {
      for (final record in _demoPayments) {
        records.add((
          name: record.type,
          date: record.date,
          method: record.method,
          rm: record.amount,
          status: record.status,
          waiting: false,
          iso: '',
        ));
      }
    }

    Widget body;
    if (_live && _extrasLoading) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.brand,
            ),
          ),
        ),
      );
    } else {
      final shown = records.take(4).toList();
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _totalBox(
                  label: 'Telah dibayar',
                  value: 'RM ${_paidTotal.toStringAsFixed(2)}',
                  color: AppColors.success,
                  fill: AppColors.successSoft,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _totalBox(
                  label: 'Tertunggak',
                  value: 'RM ${_outstanding.toStringAsFixed(2)}',
                  color: _outstanding > 0 ? AppColors.danger : AppColors.muted,
                  fill: _outstanding > 0
                      ? AppColors.dangerSoft
                      : const Color(0xFFF2F4F7),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (shown.isEmpty)
            _emptyRow('Tiada rekod bayaran yuran untuk ahli ini.')
          else
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _paymentRow(shown[i]),
            ],
          if (records.length > shown.length) ...[
            const SizedBox(height: 8),
            Text(
              '+${records.length - shown.length} rekod lain',
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
          ],
        ],
      );
    }

    return SectionCard(title: 'Pembayaran Yuran', child: body);
  }

  Widget _totalBox({
    required String label,
    required String value,
    required Color color,
    required Color fill,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: T.micro.copyWith(fontSize: 8.5, color: color)),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.number.copyWith(fontSize: 16, color: AppColors.ink),
          ),
        ],
      ),
    );
  }

  Widget _paymentRow(
    ({
      String name,
      String date,
      String method,
      double rm,
      String status,
      bool waiting,
      String iso,
    })
    record,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontSize: 11.5, color: AppColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  '${record.date} · ${record.method}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'RM ${record.rm.toStringAsFixed(2)}',
                style: T.label.copyWith(fontSize: 11.5, color: AppColors.ink),
              ),
              const SizedBox(height: 4),
              StatusChip(label: record.status, showDot: false),
            ],
          ),
          if (record.waiting) ...[
            const SizedBox(width: 10),
            PrimaryButton(
              label: 'Bayar',
              icon: Icons.payments_outlined,
              small: true,
              onTap: () => _openPaymentDialog(record.iso),
            ),
          ],
        ],
      ),
    );
  }

  String _methodLabel(String method) {
    switch (method.toUpperCase()) {
      case 'CASH':
        return 'Tunai';
      case 'CARD':
        return 'Kad';
      case 'E-WALLET':
        return 'E-Wallet';
      case 'FPX':
        return 'FPX';
      default:
        return method.isEmpty ? '—' : method;
    }
  }

  String _feeStatusLabel(String status) {
    switch (status) {
      case 'PAID':
        return 'Dibayar';
      case 'WAITING':
        return 'Menunggu';
      case 'HOLD':
        return 'Ditahan';
      default:
        return '—';
    }
  }

  // ---------------------------------------------------------------------------
  // Dialog: Rekod Bayaran (sama dengan Tambah Yuran)
  // ---------------------------------------------------------------------------

  Future<void> _openPaymentDialog([String initialIso = '']) async {
    if (!_live) {
      showAppSnack(
        context,
        'Mod demo: rekod bayaran tidak disimpan ke pelayan.',
      );
      return;
    }
    final actor = AppSession.instance.user?.id ?? 0;
    if (actor <= 0) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final formKey = GlobalKey<_CreateFeeFormState>();
    var initialFeeIso = initialIso;
    if (initialFeeIso.isEmpty) {
      for (final fee in _fees) {
        if (fee.status == 'WAITING' && fee.feeIso.isNotEmpty) {
          initialFeeIso = fee.feeIso;
          break;
        }
      }
    }
    final done = await showAppDialog<bool>(
      context,
      title: 'Daftar Yuran',
      subtitle: 'Rekod yuran baharu akan ditetapkan sebagai Dibayar.',
      width: 520,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Simpan Yuran',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _CreateFeeForm(
        key: formKey,
        actorId: actor,
        memberId: _current.id,
        memberName: _current.name,
        memberMykad: _current.ic,
        initialFeeIso: initialFeeIso,
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Rekod yuran baharu direkodkan sebagai Dibayar.');
      _loadExtras();
    }
  }

  // ---------------------------------------------------------------------------
  // Dialog: Hantar E-mel
  // ---------------------------------------------------------------------------

  Future<void> _openEmailDialog() async {
    if (!_live) {
      showAppSnack(context, 'Mod demo: e-mel tidak dihantar.');
      return;
    }
    if (_current.email.isEmpty) {
      showAppSnack(context, 'Ahli tiada alamat e-mel.', error: true);
      return;
    }
    final actor = AppSession.instance.user?.id ?? 0;
    if (actor <= 0) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final formKey = GlobalKey<_MemberEmailFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Hantar E-mel',
      subtitle: '${_current.name} · ${_current.email}',
      width: 520,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Hantar E-mel',
          icon: Icons.send_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _MemberEmailForm(
        key: formKey,
        actorId: actor,
        memberId: _current.id,
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'E-mel dihantar kepada ${_current.email}.');
    }
  }

  // ---------------------------------------------------------------------------
  // Simpan / Hapus
  // ---------------------------------------------------------------------------

  Map<String, String> _validate() {
    final errors = <String, String>{};
    if (_name.text.trim().length < 3) {
      errors['name'] = 'Masukkan nama penuh.';
    }
    final email = _email.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@gmail\.com$').hasMatch(email)) {
      errors['email'] = 'Guna alamat e-mel @gmail.com sahaja.';
    }
    final digits = nationalPhoneDigits(_tel.text);
    if (digits.length < 9 || digits.length > 10) {
      errors['tel'] = 'Masukkan nombor telefon yang sah tanpa -.';
    }
    final address = _address.text.trim();
    if (address.isNotEmpty && address.length < 5) {
      errors['address'] = 'Masukkan alamat.';
    }
    final mykad = _mykad.text.replaceAll(RegExp(r'\D'), '');
    if (mykad.length != 12) {
      errors['mykad'] = 'Masukkan 12 digit MyKad tanpa -.';
    }
    if (_stateId <= 0) {
      errors['state'] = 'Pilih negeri.';
    }
    return errors;
  }

  Future<void> _save() async {
    final errors = _validate();
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    if (!_live) {
      showAppSnack(context, 'Mod demo: perubahan tidak disimpan ke pelayan.');
      return;
    }
    final actor = AppSession.instance.user?.id ?? 0;
    if (actor <= 0) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final mykad = _mykad.text.replaceAll(RegExp(r'\D'), '');
    final formKey = GlobalKey<_PasswordActionFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Simpan Maklumat Ahli',
      subtitle: _current.name,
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
          final updated = await Api.adminUpdateUser(
            user: actor,
            id: _current.id,
            name: _name.text.trim().toUpperCase(),
            email: _email.text.trim().toLowerCase(),
            tel: e164Phone(_tel.text),
            address: _address.text.trim(),
            mykad: mykad,
            stateId: _stateId,
            password: password,
          );
          if (!mounted) return;
          setState(() {
            _current = updated.toMember();
            _name.text = updated.name;
            _mykad.text = updated.mykad.replaceAll(RegExp(r'\D'), '');
            _email.text = updated.email;
            _tel.text = formatNationalPhone(updated.tel);
            _address.text = updated.address;
            _stateId = updated.stateId;
            _errors = const {};
          });
          final session = AppSession.instance.user;
          if (session != null && session.id == updated.id) {
            AppSession.instance.updateUser(updated);
          }
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Maklumat ahli dikemas kini.');
      widget.onUpdated?.call();
      _loadExtras();
    }
  }

  Future<void> _applyTransfer() =>
      _openApplicationDialog('TRANSFER');

  Future<void> _applyBerhenti() =>
      _openApplicationDialog('BERHENTI');

  Future<void> _openApplicationDialog(String type) async {
    if (!_live) {
      showAppSnack(
        context,
        'Mod demo: permohonan tidak dihantar ke pelayan.',
      );
      return;
    }
    final actor = AppSession.instance.user?.id ?? 0;
    if (actor <= 0) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final isTransfer = type == 'TRANSFER';
    final formKey = GlobalKey<_ApplyApplicationFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: isTransfer
          ? 'Mohon Tukar Pertubuhan'
          : 'Mohon Berhenti Keahlian',
      subtitle: _current.name,
      width: 520,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Hantar Permohonan',
          icon: Icons.send_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _ApplyApplicationForm(
        key: formKey,
        type: type,
        actorId: actor,
        memberId: _current.id,
        memberName: _current.name,
        currents: _memberships,
      ),
    );
    if (done == true && mounted) {
      showAppSnack(
        context,
        isTransfer
            ? 'Permohonan tukar pertubuhan dihantar untuk kelulusan.'
            : 'Permohonan berhenti keahlian dihantar untuk kelulusan.',
      );
      widget.onUpdated?.call();
      _loadExtras();
    }
  }

  Future<void> _delete() async {
    if (!_live) {
      showAppSnack(
        context,
        'Padam hanya tersedia untuk data langsung.',
        error: true,
      );
      return;
    }
    final actor = AppSession.instance.user?.id ?? 0;
    if (actor <= 0) {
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
      title: 'Hapus Ahli',
      subtitle: _current.name,
      width: 460,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Hapus',
          icon: Icons.delete_outline_rounded,
          color: AppColors.danger,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PasswordActionForm(
        key: formKey,
        warning: 'Rekod ahli akan dipadam secara kekal dan tidak boleh dikembalikan.',
        note: 'Pengesahan kata laluan diperlukan untuk tindakan pemadaman.',
        action: (password) =>
            Api.deleteUser(user: actor, id: _current.id, password: password),
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Ahli ${_current.name} telah dihapus.');
      if (widget.onDeleted != null) {
        widget.onDeleted!();
      } else {
        widget.onClose?.call();
      }
    }
  }
}

class _ApplyApplicationForm extends StatefulWidget {
  const _ApplyApplicationForm({
    super.key,
    required this.type,
    required this.actorId,
    required this.memberId,
    required this.memberName,
    required this.currents,
  });

  final String type;
  final int actorId;
  final int memberId;
  final String memberName;
  final List<LokalitiMembership> currents;

  @override
  State<_ApplyApplicationForm> createState() => _ApplyApplicationFormState();
}

class _ApplyApplicationFormState extends State<_ApplyApplicationForm> {
  final _excuse = TextEditingController();
  List<LokalitiInfo>? _options;
  String? _loadError;
  String? _targetId;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  bool get _isTransfer => widget.type == 'TRANSFER';

  @override
  void initState() {
    super.initState();
    if (_isTransfer) _loadOptions();
  }

  @override
  void dispose() {
    _excuse.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final list = await Api.lokaliti();
      if (!mounted) return;
      setState(() => _options = list);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'Senarai pertubuhan tidak dapat dimuatkan.');
    }
  }

  Future<void> submit() async {
    if (_busy) return;
    final errors = <String, String>{};
    if (_isTransfer && (_targetId == null || _targetId!.isEmpty)) {
      errors['lokaliti'] = 'Pilih pertubuhan baharu.';
    }
    if (_excuse.text.trim().isEmpty) {
      errors['excuse'] = _isTransfer
          ? 'Masukkan alasan pertukaran.'
          : 'Masukkan alasan berhenti keahlian.';
    }
    setState(() {
      _errors = errors;
      _error = null;
    });
    if (errors.isNotEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.applyMemberApplication(
        user: widget.actorId,
        id: widget.memberId,
        type: widget.type,
        excuse: _excuse.text.trim(),
        lokaliti: int.tryParse(_targetId ?? '') ?? 0,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errors = error.errors;
        _error = error.errors.isEmpty ? error.message : null;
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
    final currentIds = {for (final item in widget.currents) item.id};
    final options = _options
        ?.where((item) => !currentIds.contains(item.id))
        .toList();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pertubuhan semasa',
                style: T.micro.copyWith(
                  fontSize: 8.5,
                  letterSpacing: 0.8,
                  color: AppColors.faint,
                ),
              ),
              const SizedBox(height: 5),
              if (widget.currents.isEmpty)
                Text(
                  'Tiada pertubuhan aktif',
                  style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
                )
              else
                for (final item in widget.currents)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: AppColors.faint,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            item.typeName.isEmpty
                                ? item.name
                                : '${item.name} · ${item.typeName}',
                            style: T.label.copyWith(
                              fontSize: 11.5,
                              color: AppColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        if (_isTransfer) ...[
          const SizedBox(height: 14),
          if (options == null)
            if (_loadError == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else ...[
              Text(
                _loadError!,
                style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.danger),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: GhostButton(
                  label: 'Cuba lagi',
                  small: true,
                  onTap: () {
                    setState(() => _loadError = null);
                    _loadOptions();
                  },
                ),
              ),
            ]
          else
            SearchPickerField(
              label: 'Pertubuhan baharu',
              hint: 'Pilih pertubuhan baharu',
              searchHint: 'Cari pertubuhan...',
              value: _targetId,
              errorText: _errors['lokaliti'],
              options: [
                for (final item in options)
                  PickerOption(
                    value: '${item.id}',
                    label: item.shortName,
                    detail: item.iso.isEmpty
                        ? item.typeName
                        : '${item.iso} · ${item.typeName}',
                  ),
              ],
              onChanged: (value) => setState(() {
                _targetId = value;
                _errors = Map.of(_errors)..remove('lokaliti');
              }),
            ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 14),
          InfoBanner(
            text: _error!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
        ],
        const SizedBox(height: 14),
        AppTextField(
          label: _isTransfer ? 'Alasan pertukaran' : 'Alasan berhenti keahlian',
          hint: _isTransfer
              ? 'Nyatakan sebab ingin bertukar pertubuhan'
              : 'Nyatakan sebab ingin berhenti keahlian',
          controller: _excuse,
          maxLines: 3,
          errorText: _errors['excuse'],
          onChanged: (_) {
            if (_errors.containsKey('excuse')) {
              setState(() => _errors = Map.of(_errors)..remove('excuse'));
            }
          },
        ),
        const SizedBox(height: 12),
        Text(
          _isTransfer
              ? 'Permohonan tukar pertubuhan akan dihantar untuk kelulusan pengurusan.'
              : 'Permohonan berhenti keahlian akan dihantar untuk kelulusan pengurusan.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}

class _CreateFeeForm extends StatefulWidget {
  const _CreateFeeForm({
    super.key,
    required this.actorId,
    required this.memberId,
    required this.memberName,
    required this.memberMykad,
    this.initialFeeIso = '',
  });

  final int actorId;
  final int memberId;
  final String memberName;
  final String memberMykad;
  final String initialFeeIso;

  @override
  State<_CreateFeeForm> createState() => _CreateFeeFormState();
}

class _CreateFeeFormState extends State<_CreateFeeForm> {
  final _payRef = TextEditingController();
  final _password = TextEditingController();
  List<FeeInfo>? _fees;
  String? _loadError;
  String? _feeId;
  String _method = 'CASH';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _payRef.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final fees = await Api.fees();
      String? initial;
      if (widget.initialFeeIso.isNotEmpty) {
        for (final fee in fees) {
          if (fee.iso == widget.initialFeeIso) {
            initial = '${fee.id}';
            break;
          }
        }
      }
      initial ??= fees.isEmpty ? null : '${fees.first.id}';
      if (!mounted) return;
      setState(() {
        _fees = fees;
        _feeId = initial;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadError = 'Senarai jenis yuran tidak dapat dimuatkan.');
    }
  }

  FeeInfo? get _selectedFee {
    final id = int.tryParse(_feeId ?? '');
    if (id == null) return null;
    for (final fee in _fees ?? const <FeeInfo>[]) {
      if (fee.id == id) return fee;
    }
    return null;
  }

  void _clearError(String key) {
    if (_errors.containsKey(key)) {
      setState(() => _errors = Map.of(_errors)..remove(key));
    }
  }

  Future<void> submit() async {
    if (_busy) return;
    final errors = <String, String>{};
    final fee = int.tryParse(_feeId ?? '') ?? 0;
    if (fee <= 0) errors['fees'] = 'Pilih jenis yuran.';
    if (_password.text.trim().isEmpty) {
      errors['password'] = 'Masukkan kata laluan anda.';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.createUserFee(
        user: widget.actorId,
        member: widget.memberId,
        fees: fee,
        method: _method,
        payRef: _payRef.text.trim(),
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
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
    if (_fees == null) {
      if (_loadError == null) {
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _loadError!,
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.danger),
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: 'Cuba lagi',
            small: true,
            onTap: () {
              setState(() => _loadError = null);
              _loadOptions();
            },
          ),
        ],
      );
    }

    final fee = _selectedFee;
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.person_outline_rounded,
                size: 18,
                color: AppColors.inkSoft,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.memberName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.label.copyWith(
                        fontSize: 12,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.memberMykad.isEmpty
                          ? 'Ahli terpilih'
                          : widget.memberMykad,
                      style: T.bodySm.copyWith(
                        fontSize: 10.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: 'Jenis yuran',
          hint: 'Pilih jenis yuran',
          searchHint: 'Cari jenis yuran...',
          value: _feeId,
          errorText: _errors['fees'],
          options: [
            for (final item in _fees!)
              PickerOption(
                value: '${item.id}',
                label: item.name,
                detail: '${item.iso} · ${item.amountLabel}',
              ),
          ],
          onChanged: (v) {
            setState(() {
              _feeId = v;
              _errors = Map.of(_errors)..remove('fees');
            });
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Kaedah bayaran',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        SearchPickerField(
          hint: 'Pilih kaedah',
          searchHint: 'Cari kaedah...',
          value: _method,
          errorText: _errors['method'],
          options: const [
            PickerOption(value: 'CASH', label: 'Tunai'),
            PickerOption(value: 'FPX', label: 'FPX'),
            PickerOption(value: 'CARD', label: 'Kad'),
            PickerOption(value: 'E-WALLET', label: 'E-Wallet'),
          ],
          onChanged: (v) => setState(() => _method = v ?? _method),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'No. rujukan bayaran (pilihan)',
          hint: 'Contoh: FPX123456',
          controller: _payRef,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.brandTint,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.brand.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.payments_rounded,
                size: 18,
                color: AppColors.brandDeep,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  'Jumlah yuran',
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              Text(
                fee == null ? '—' : 'RM ${fee.rm.toStringAsFixed(2)}',
                style: T.label.copyWith(
                  fontSize: 15,
                  color: AppColors.brandDeep,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Kata laluan anda',
          hint: 'Masukkan kata laluan',
          controller: _password,
          obscure: true,
          errorText: _errors['password'],
          onChanged: (_) => _clearError('password'),
          onFieldSubmitted: (_) => submit(),
        ),
        const SizedBox(height: 12),
        Text(
          'Status rekod baharu ditetapkan sebagai Dibayar.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}

class _MemberEmailForm extends StatefulWidget {
  const _MemberEmailForm({
    super.key,
    required this.actorId,
    required this.memberId,
  });

  final int actorId;
  final int memberId;

  @override
  State<_MemberEmailForm> createState() => _MemberEmailFormState();
}

class _MemberEmailFormState extends State<_MemberEmailForm> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _attachmentName = '';
  String _attachmentMime = '';
  String _attachmentData = '';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final picked = await pickFileData(
      accept: '',
      maxBytes: 8 * 1024 * 1024,
    );
    if (!mounted) return;
    final file = picked.file;
    if (file == null) return;
    setState(() {
      _attachmentName = file.name;
      _attachmentMime = file.mime;
      _attachmentData = file.dataUrl;
      _errors = Map.of(_errors)..remove('attachment');
    });
  }

  void _clearAttachment() {
    setState(() {
      _attachmentName = '';
      _attachmentMime = '';
      _attachmentData = '';
    });
  }

  Future<void> submit() async {
    if (_busy) return;
    final errors = <String, String>{};
    if (_subject.text.trim().length < 3) {
      errors['subject'] = 'Masukkan tajuk e-mel.';
    }
    if (_message.text.trim().length < 10) {
      errors['message'] = 'Mesej sekurang-kurangnya 10 aksara.';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      await Api.sendMemberEmail(
        user: widget.actorId,
        id: widget.memberId,
        subject: _subject.text.trim(),
        message: _message.text.trim(),
        attachmentName: _attachmentName,
        attachmentMime: _attachmentMime,
        attachmentData: _attachmentData,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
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
          label: 'Tajuk',
          hint: 'Contoh: Makluman mesyuarat cawangan',
          controller: _subject,
          errorText: _errors['subject'],
          onChanged: (_) =>
              setState(() => _errors = Map.of(_errors)..remove('subject')),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Mesej',
          hint: 'Tulis mesej kepada ahli...',
          controller: _message,
          maxLines: 5,
          errorText: _errors['message'],
          onChanged: (_) =>
              setState(() => _errors = Map.of(_errors)..remove('message')),
        ),
        const SizedBox(height: 14),
        Text(
          'Lampiran (pilihan)',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.attach_file_rounded,
                size: 18,
                color: AppColors.inkSoft,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  _attachmentName.isEmpty
                      ? 'Tiada fail dipilih'
                      : _attachmentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.bodySm.copyWith(
                    fontSize: 11.5,
                    color: _attachmentName.isEmpty
                        ? AppColors.faint
                        : AppColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (_attachmentName.isNotEmpty) ...[
                GhostButton(
                  label: 'Buang',
                  small: true,
                  onTap: _clearAttachment,
                ),
                const SizedBox(width: 6),
              ],
              GhostButton(
                label: _attachmentName.isEmpty ? 'Pilih fail' : 'Tukar fail',
                small: true,
                onTap: _pickFile,
              ),
            ],
          ),
        ),
        if (_errors['attachment'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _errors['attachment']!,
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.danger),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'E-mel dihantar daripada akaun urus setia kepada alamat e-mel ahli.',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
      ],
    );
  }
}

class _PasswordActionForm extends StatefulWidget {
  const _PasswordActionForm({
    super.key,
    required this.action,
    this.note,
    this.warning,
  });

  final Future<void> Function(String password) action;
  final String? note;
  final String? warning;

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
        if (widget.warning != null) ...[
          InfoBanner(
            text: widget.warning!,
            icon: Icons.warning_amber_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 16),
        ],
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
