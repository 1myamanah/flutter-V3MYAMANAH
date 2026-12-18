import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/file_download.dart';
import '../../utils/lokaliti_profile_pdf.dart';
import '../../utils/phone.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/common.dart';
import '../../widgets/finance_account_form.dart';
import 'activity_edit_page.dart';

const _levels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];

int _rankOf(String name) {
  final index = _levels.indexOf(name.toUpperCase());
  return index < 0 ? _levels.length : index;
}

String _labelCase(String value) {
  if (value.isEmpty) return value;
  return value
      .toLowerCase()
      .split(' ')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

class _TypeRadioField extends StatelessWidget {
  const _TypeRadioField({
    required this.types,
    required this.value,
    required this.onChanged,
    this.errorText,
  });

  final List<LokalitiTypeInfo> types;
  final String value;
  final ValueChanged<String?> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Jenis pertubuhan',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 0; i < types.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: _option(types[i])),
            ],
          ],
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
          ),
        ],
      ],
    );
  }

  Widget _option(LokalitiTypeInfo type) {
    final selected = value == '${type.id}';
    return InkWell(
      onTap: () => onChanged('${type.id}'),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.brand : AppColors.line,
                  width: 2,
                ),
              ),
              child: selected
                  ? Center(
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.brand,
                          shape: BoxShape.circle,
                        ),
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _labelCase(type.name),
                  maxLines: 1,
                  style: T.body.copyWith(
                    fontSize: 12.5,
                    color: AppColors.ink,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PertubuhanDetailPage extends StatefulWidget {
  const PertubuhanDetailPage({
    super.key,
    required this.lokaliti,
    required this.all,
    required this.types,
    required this.onClose,
    this.onUpdated,
    this.onDeleted,
  });

  final LokalitiInfo lokaliti;
  final List<LokalitiInfo> all;
  final List<LokalitiTypeInfo> types;
  final VoidCallback onClose;
  final VoidCallback? onUpdated;
  final VoidCallback? onDeleted;

  @override
  State<PertubuhanDetailPage> createState() => _PertubuhanDetailPageState();
}

class _PertubuhanDetailPageState extends State<PertubuhanDetailPage> {
  late LokalitiInfo _current = widget.lokaliti;
  late final TextEditingController _name = TextEditingController(
    text: _current.name,
  );
  late final TextEditingController _name2 = TextEditingController(
    text: _current.name2,
  );
  late final TextEditingController _tel = TextEditingController(
    text: formatNationalPhone(_current.tel),
  );
  late final TextEditingController _email = TextEditingController(
    text: _current.email,
  );
  late final TextEditingController _address = TextEditingController(
    text: _current.address,
  );
  late String _typeId = _typeIdForName(_current.typeName);
  late Map<int, String> _levelIds = _initialLevelIds();

  List<LokalitiPerson>? _people;
  bool _peopleFailed = false;
  Map<String, String> _errors = const {};

  List<RoleInfo> _roles = const [];
  List<LiveUser> _members = const [];
  bool _poolLoading = false;
  bool _poolFailed = false;
  String _roleId = '';
  String _memberId = '';
  final List<_PimpinanEntry> _picks = [];
  final TextEditingController _pimpinanSearch = TextEditingController();
  final GlobalKey _pimpinanPickerKey = GlobalKey();
  String _pimpinanQuery = '';
  LokalitiPerson? _editingPerson;

  final _financeKey = GlobalKey<FinanceAccountFormState>();
  List<FinanceAccInfo>? _accounts;
  bool _accountsFailed = false;

  List<ActivityInfo>? _kegiatan;
  List<AduanInfo>? _aduanKegiatan;
  Set<String> _mesyuaratTypeIds = const {};
  bool _kegiatanFailed = false;
  bool _downloadingPdf = false;
  String _tab = 'Aktiviti';

  @override
  void initState() {
    super.initState();
    _loadPeople();
    _loadAccounts();
    _loadKegiatan();
    _loadPimpinanPool();
  }

  @override
  void dispose() {
    _name.dispose();
    _name2.dispose();
    _tel.dispose();
    _email.dispose();
    _address.dispose();
    _pimpinanSearch.dispose();
    super.dispose();
  }

  String _typeIdForName(String name) {
    for (final type in widget.types) {
      if (type.name.toUpperCase() == name.toUpperCase()) return '${type.id}';
    }
    return '';
  }

  Future<void> _loadPeople() async {
    if (!AppSession.instance.isLive) {
      setState(() => _people = const []);
      return;
    }
    setState(() {
      _people = null;
      _peopleFailed = false;
    });
    try {
      final detail = await Api.lokalitiDetail(_current.id);
      if (!mounted) return;
      setState(() => _people = detail.people);
    } catch (_) {
      if (!mounted) return;
      setState(() => _peopleFailed = true);
    }
  }

  Future<void> _loadAccounts() async {
    if (!AppSession.instance.isLive) {
      setState(() => _accounts = const []);
      return;
    }
    setState(() {
      _accounts = null;
      _accountsFailed = false;
    });
    try {
      final accounts = await Api.financeAccs(locality: _current.id);
      if (!mounted) return;
      setState(() => _accounts = accounts);
    } catch (_) {
      if (!mounted) return;
      setState(() => _accountsFailed = true);
    }
  }

  Future<void> _loadKegiatan() async {
    if (!AppSession.instance.isLive) {
      setState(() {
        _kegiatan = const [];
        _aduanKegiatan = const [];
      });
      return;
    }
    setState(() {
      _kegiatan = null;
      _kegiatanFailed = false;
    });
    try {
      final activities = await Api.activities(lokaliti: _current.id);
      final aduan = await Api.complaints(lokaliti: _current.id);
      final types = await Api.activityTypes();
      if (!mounted) return;
      setState(() {
        _kegiatan = activities;
        _aduanKegiatan = aduan;
        _mesyuaratTypeIds = {
          for (final type in types)
            if (type.group.toUpperCase() == 'MESYUARAT') '${type.id}',
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _kegiatanFailed = true);
    }
  }

  LokalitiTypeInfo? get _selectedType {
    for (final type in widget.types) {
      if ('${type.id}' == _typeId) return type;
    }
    return null;
  }

  int get _selectedRank => _rankOf(_selectedType?.name ?? '');

  LokalitiPerson? get _setiausaha {
    LokalitiPerson? fallback;
    for (final person in _people ?? const <LokalitiPerson>[]) {
      final role = person.roleName.toUpperCase();
      if (role == 'SETIAUSAHA') return person;
      if (fallback == null && role.contains('SETIAUSAHA')) fallback = person;
    }
    return fallback;
  }

  Future<void> _loadPimpinanPool() async {
    if (!AppSession.instance.isLive) {
      setState(() => _poolFailed = true);
      return;
    }
    setState(() {
      _poolLoading = true;
      _poolFailed = false;
    });
    try {
      final roles = await Api.roles();
      final users = await Api.users();
      if (!mounted) return;
      final members =
          users
              .where((u) => (u.roleName ?? '').toUpperCase() == 'AHLI')
              .toList()
            ..sort((a, b) => a.name.compareTo(b.name));
      final roleList = roles.toList()..sort((a, b) => a.id.compareTo(b.id));
      setState(() {
        _roles = roleList;
        _members = members;
        _poolLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _poolLoading = false;
        _poolFailed = true;
      });
    }
  }

  int _remainingFor(RoleInfo role) {
    final used = _picks.where((pick) => pick.role.id == role.id).length;
    return role.vacant - used;
  }

  List<RoleInfo> get _roleOptions {
    final typeId = int.tryParse(_typeId) ?? 0;
    final editingRoleId = _editingPerson?.roleId ?? 0;
    return _roles
        .where(
          (role) =>
              role.name.toUpperCase() != 'AHLI' &&
              (typeId == 0 || role.lokalitiType == typeId) &&
              (_remainingFor(role) > 0 || role.id == editingRoleId),
        )
        .toList();
  }

  List<LiveUser> get _memberOptions {
    final excluded = {
      for (final pick in _picks) pick.person.id,
      for (final person in _people ?? const <LokalitiPerson>[])
        if (person.userId != _editingPerson?.userId) person.userId,
    };
    return _members.where((u) => !excluded.contains(u.id)).toList();
  }

  void _beginEditPimpinan(LokalitiPerson person) {
    var roleId = person.roleId;
    if (roleId <= 0) {
      for (final role in _roles) {
        if (role.name.toUpperCase() == person.roleName.toUpperCase()) {
          roleId = role.id;
          break;
        }
      }
    }
    setState(() {
      _editingPerson = person;
      _roleId = roleId > 0 ? '$roleId' : '';
      _memberId = '${person.userId}';
      _errors = Map.of(_errors)..remove('pimpinan');
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _pimpinanPickerKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: 0.08,
        );
      }
    });
  }

  void _cancelEditPimpinan() {
    setState(() {
      _editingPerson = null;
      _roleId = '';
      _memberId = '';
      _errors = Map.of(_errors)..remove('pimpinan');
    });
  }

  Future<void> _submitEditPimpinan() async {
    final editing = _editingPerson;
    if (editing == null) return;
    final roleId = int.tryParse(_roleId) ?? 0;
    final memberId = int.tryParse(_memberId) ?? 0;
    RoleInfo? picked;
    for (final item in _roles) {
      if (item.id == roleId) picked = item;
    }
    if (picked == null || memberId <= 0) {
      setState(
        () => _errors = Map.of(_errors)
          ..['pimpinan'] = 'Pilih jawatan dan ahli terlebih dahulu.',
      );
      return;
    }
    final role = picked;
    if (role.id != editing.roleId && _remainingFor(role) <= 0) {
      setState(
        () => _errors = Map.of(_errors)
          ..['pimpinan'] =
              'Jawatan ${_labelCase(role.name)} tiada kekosongan lagi.',
      );
      return;
    }
    final user = AppSession.instance.user?.id ?? 0;
    if (user <= 0) {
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
      title: 'Ubah Pimpinan',
      subtitle: editing.name.isEmpty ? 'Ahli' : editing.name,
      width: 460,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Sahkan & Ubah',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
      child: _PasswordActionForm(
        key: formKey,
        note: 'Pengesahan kata laluan diperlukan untuk mengubah pimpinan.',
        action: (password) async {
          await Api.updateLokalitiPimpinan(
            user: user,
            lokaliti: _current.id,
            person: editing.userId,
            newUser: memberId,
            role: role.id,
            password: password,
          );
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Maklumat pimpinan dikemas kini.');
      setState(() {
        _editingPerson = null;
        _roleId = '';
        _memberId = '';
        _errors = Map.of(_errors)..remove('pimpinan');
      });
      widget.onUpdated?.call();
      _loadPeople();
      _loadPimpinanPool();
    }
  }

  void _addPick() {
    final roleId = int.tryParse(_roleId) ?? 0;
    final memberId = int.tryParse(_memberId) ?? 0;
    RoleInfo? role;
    for (final item in _roles) {
      if (item.id == roleId) role = item;
    }
    LiveUser? person;
    for (final item in _members) {
      if (item.id == memberId) person = item;
    }
    if (role == null || person == null) {
      setState(
        () => _errors = Map.of(_errors)
          ..['pimpinan'] = 'Pilih jawatan dan ahli terlebih dahulu.',
      );
      return;
    }
    if (_remainingFor(role) <= 0) {
      setState(
        () => _errors = Map.of(_errors)
          ..['pimpinan'] =
              'Jawatan ${_labelCase(role!.name)} tiada kekosongan lagi.',
      );
      return;
    }
    setState(() {
      _picks.add(_PimpinanEntry(person: person!, role: role!));
      _roleId = '';
      _memberId = '';
      _errors = Map.of(_errors)..remove('pimpinan');
    });
  }

  void _removePick(int index) {
    setState(() => _picks.removeAt(index));
  }

  String _fmtNum(int value) {
    final text = value.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      if (i > 0 && (text.length - i) % 3 == 0) buffer.write(',');
      buffer.write(text[i]);
    }
    return buffer.toString();
  }

  bool _isDescendant(int candidateId) {
    final byId = {for (final row in widget.all) row.id: row};
    var current = byId[candidateId];
    for (var guard = 0; current != null && guard < 16; guard++) {
      if (current.id == _current.id) return true;
      current = current.parentId > 0 ? byId[current.parentId] : null;
    }
    return false;
  }

  Map<int, String> _initialLevelIds() {
    final byId = {for (final row in widget.all) row.id: row};
    final ids = <int, String>{};
    LokalitiInfo? node = _current.parentId > 0 ? byId[_current.parentId] : null;
    for (var guard = 0; node != null && guard < 16; guard++) {
      final row = node;
      ids.putIfAbsent(_rankOf(row.typeName), () => '${row.id}');
      node = row.parentId > 0 ? byId[row.parentId] : null;
    }
    return ids;
  }

  List<LokalitiInfo> _levelOptions(int rank) {
    final under = rank > 0 ? (_levelIds[rank - 1] ?? '') : '';
    final options =
        widget.all
            .where(
              (row) =>
                  _rankOf(row.typeName) == rank &&
                  row.id != _current.id &&
                  !_isDescendant(row.id) &&
                  (under.isEmpty || '${row.parentId}' == under),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return options;
  }

  String get _parentPick =>
      _selectedRank > 0 ? (_levelIds[_selectedRank - 1] ?? '') : '';

  void _setLevel(int rank, String? value) {
    final next = Map.of(_levelIds);
    if ((value ?? '').isEmpty) {
      next.remove(rank);
    } else {
      next[rank] = value!;
    }
    final byId = {for (final row in widget.all) row.id: row};
    for (var level = rank + 1; level < _levels.length; level++) {
      final id = next[level];
      if (id == null) continue;
      final row = byId[int.tryParse(id)];
      final parent = next[level - 1];
      if (row == null ||
          parent == null ||
          parent.isEmpty ||
          '${row.parentId}' != parent) {
        next.remove(level);
      }
    }
    setState(() {
      _levelIds = next;
      _errors = Map.of(_errors)..remove('parent');
    });
  }

  void _onTypeChanged(String? value) {
    if ((value ?? '') == _typeId) return;
    setState(() {
      _typeId = value ?? '';
      // Keep the current hierarchy chain preselected on every level.
      _levelIds = _initialLevelIds();
      _errors = Map.of(_errors)
        ..remove('type')
        ..remove('parent');
    });
  }

  String get _status => _current.holders > 0 ? 'AKTIF' : 'TIDAK AKTIF';

  Map<String, String> _validate() {
    final errors = <String, String>{};
    if (_name.text.trim().length < 3) {
      errors['name'] = 'Masukkan nama pertubuhan (minimum 3 aksara).';
    }
    if (_name2.text.trim().length > 50) {
      errors['name2'] = 'Nama pendek terlalu panjang.';
    }
    if (_selectedType == null) {
      errors['type'] = 'Pilih jenis pertubuhan.';
    } else if (_selectedRank > 0 && _parentPick.isEmpty) {
      errors['parent'] = 'Pilih induk pertubuhan.';
    }
    final email = _email.text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      errors['email'] = 'Format e-mel tidak sah.';
    }
    final accountError = _financeKey.currentState?.validate();
    if (accountError != null) errors['accounts'] = accountError;
    return errors;
  }

  Future<void> _save() async {
    final errors = _validate();
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    final user = AppSession.instance.user?.id ?? 0;
    if (user <= 0) {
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
      title: 'Simpan Maklumat Pertubuhan',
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
          final updated = await Api.updateLokaliti(
            user: user,
            id: _current.id,
            name: _name.text.trim().toUpperCase(),
            name2: _name2.text.trim().toUpperCase(),
            type: int.tryParse(_typeId) ?? 0,
            parent: _selectedRank > 0 ? int.tryParse(_parentPick) ?? 0 : 0,
            tel: e164Phone(_tel.text),
            email: _email.text.trim(),
            address: _address.text.trim(),
            password: password,
            accounts: _financeKey.currentState?.accounts() ?? const [],
            pimpinan: [
              for (final pick in _picks)
                PimpinanPick(user: pick.person.id, role: pick.role.id),
            ],
          );
          if (!mounted) return;
          setState(() {
            _current = updated;
            _name2.text = updated.name2;
            _errors = const {};
            _picks.clear();
            _editingPerson = null;
            _roleId = '';
            _memberId = '';
          });
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Maklumat pertubuhan dikemas kini.');
      widget.onUpdated?.call();
      _loadPeople();
      _loadAccounts();
      _loadPimpinanPool();
    }
  }

  Future<void> _delete() async {
    final user = AppSession.instance.user?.id ?? 0;
    if (user <= 0) {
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
      title: 'Hapus Pertubuhan',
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
        warning: 'Rekod pertubuhan akan dipadam secara kekal dan tidak boleh dikembalikan.',
        note: 'Pengesahan kata laluan diperlukan untuk tindakan pemadaman.',
        action: (password) =>
            Api.deleteLokaliti(user: user, id: _current.id, password: password),
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Pertubuhan ${_current.name} telah dihapus.');
      widget.onDeleted?.call();
      widget.onClose();
    }
  }

  Map<String, LokalitiInfo> _chainFor(LokalitiInfo current) {
    final byId = {for (final row in widget.all) row.id: row};
    final chain = <String, LokalitiInfo>{};
    LokalitiInfo? node = current;
    var guard = 0;
    while (node != null && guard < 8) {
      chain.putIfAbsent(node.typeName.toUpperCase(), () => node!);
      node = node.parentId > 0 ? byId[node.parentId] : null;
      guard++;
    }
    return chain;
  }

  Widget _pdfButton() {
    return Tooltip(
      message: 'Muat turun PDF maklumat pertubuhan',
      child: InkWell(
        onTap: _downloadingPdf ? null : _downloadPdf,
        borderRadius: BorderRadius.circular(AppRadius.button),
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.button),
            border: Border.all(color: AppColors.line),
          ),
          child: _downloadingPdf
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(
                  Icons.picture_as_pdf_outlined,
                  size: 19,
                  color: AppColors.danger,
                ),
        ),
      ),
    );
  }

  Future<void> _downloadPdf() async {
    if (_downloadingPdf) return;
    setState(() => _downloadingPdf = true);
    try {
      var people = _people;
      if (people == null) {
        final detail = await Api.lokalitiDetail(_current.id);
        people = detail.people;
        if (mounted) setState(() => _people = detail.people);
      }
      final project = AppSession.instance.project ?? await Api.project();
      final bytes = await buildLokalitiProfilePdf(
        project: project,
        lokaliti: _current,
        people: people,
        chain: _chainFor(_current),
      );
      final slug =
          (_current.rosRef.isNotEmpty ? _current.rosRef : _current.name)
              .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
      await downloadBytes(
        bytes,
        'maklumat-pertubuhan-$slug.pdf',
        type: 'application/pdf',
      );
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'PDF maklumat pertubuhan gagal dijana. Sila cuba lagi.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Pertubuhan · Profil Pertubuhan',
          title: _current.name,
          subtitle: [
            if (_current.rosRef.isNotEmpty) _current.rosRef,
            _labelCase(_current.typeName),
          ].where((part) => part.isNotEmpty).join(' · '),
          actions: [
            GhostButton(
              label: 'Kembali',
              icon: Icons.arrow_back_rounded,
              onTap: widget.onClose,
            ),
            GhostButton(
              label: 'Hapus',
              icon: Icons.delete_outline_rounded,
              danger: true,
              onTap: _delete,
            ),
            PrimaryButton(
              label: 'Simpan',
              icon: Icons.save_rounded,
              onTap: _save,
            ),
            _pdfButton(),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveSplit(
          breakpoint: 900,
          firstFlex: 7,
          secondFlex: 5,
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_editCard()],
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _financeCard(),
              const SizedBox(height: 16),
              _hierarkiCard(),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _pimpinanCard(),
        const SizedBox(height: 16),
        _kegiatanCard(),
      ],
    );
  }

  Widget _financeCard() {
    final accounts = _accounts;
    Widget body;
    if (accounts == null && !_accountsFailed) {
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
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_accountsFailed)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: InfoBanner(
                text: 'Akaun kewangan tidak dapat dimuatkan. Cuba simpan semula atau muat semula halaman.',
              ),
            ),
          FinanceAccountForm(
            key: _financeKey,
            existing: accounts ?? const [],
            includeCash: true,
            errorText: _errors['accounts'],
            onChanged: () {
              if (_errors.containsKey('accounts')) {
                setState(() => _errors = Map.of(_errors)..remove('accounts'));
              }
            },
          ),
        ],
      );
    }
    return SectionCard(
      title: 'Maklumat Kewangan',
      trailing: accounts == null
          ? null
          : StatusChip(
              label: '${accounts.length} akaun',
              tone: StatusTone.info,
              showDot: false,
            ),
      child: body,
    );
  }

  Widget _hierarkiCard() {
    final typeOptions = [...widget.types]
      ..sort((a, b) {
        final byRank = _rankOf(a.name).compareTo(_rankOf(b.name));
        return byRank != 0 ? byRank : a.id.compareTo(b.id);
      });

    return SectionCard(
      title: 'Hierarki Pertubuhan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TypeRadioField(
            types: typeOptions,
            value: _typeId,
            errorText: _errors['type'],
            onChanged: _onTypeChanged,
          ),
          if (_selectedType != null) ...[
            const SizedBox(height: 14),
            ..._selectionFields(),
          ],
        ],
      ),
    );
  }

  List<Widget> _selectionFields() {
    final rank = _selectedRank;
    if (rank < 0 || rank >= _levels.length) return const [];
    final currentRank = _rankOf(_current.typeName);
    final parentRank = rank - 1;
    final fields = <Widget>[];
    for (var level = rank; level >= 0; level--) {
      if (fields.isNotEmpty) fields.add(const SizedBox(height: 12));
      final label = _labelCase(_levels[level]);
      if (level == currentRank) {
        fields.add(
          SearchPickerField(
            label: label,
            hint: _current.name,
            value: '${_current.id}',
            enabled: false,
            options: [
              PickerOption(
                value: '${_current.id}',
                label: _current.shortName,
                detail: _current.rosRef,
              ),
            ],
            onChanged: (_) {},
          ),
        );
        continue;
      }
      final options = _levelOptions(level);
      fields.add(
        SearchPickerField(
          label: label,
          hint: options.isEmpty
              ? 'Tiada pertubuhan direkodkan'
              : 'Pilih $label',
          searchHint: 'Cari pertubuhan...',
          value: _levelIds[level] ?? '',
          enabled: options.isNotEmpty,
          options: [
            for (final row in options)
              PickerOption(
                value: '${row.id}',
                label: row.shortName,
                detail: row.rosRef,
              ),
          ],
          errorText: level == parentRank ? _errors['parent'] : null,
          onChanged: (value) => _setLevel(level, value),
        ),
      );
    }
    return fields;
  }

  Widget _editCard() {
    return SectionCard(
      title: 'Maklumat Pertubuhan',
      trailing: StatusChip(
        label: _status,
        tone: _current.holders > 0 ? StatusTone.success : StatusTone.neutral,
        showDot: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Nama pertubuhan',
            hint: 'Nama penuh pertubuhan',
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
              final ros = AppTextField(
                label: 'ROS No. Pendaftaran',
                controller: TextEditingController(
                  text: _current.rosRef.isEmpty ? '—' : _current.rosRef,
                ),
                enabled: false,
              );
              final short = AppTextField(
                label: 'Nama pendek',
                hint: 'Contoh: AMANAH MASJID TANAH',
                controller: _name2,
                inputFormatters: const [UpperCaseTextFormatter()],
                errorText: _errors['name2'],
                onChanged: (_) {
                  if (_errors.containsKey('name2')) {
                    setState(() => _errors = Map.of(_errors)..remove('name2'));
                  }
                },
              );
              if (constraints.maxWidth < 460) {
                return Column(
                  children: [ros, const SizedBox(height: 14), short],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: ros),
                  const SizedBox(width: 12),
                  Expanded(child: short),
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
              );
              final email = AppTextField(
                label: 'E-mel',
                hint: 'youremail@gmail.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                errorText: _errors['email'],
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
            hint: 'Alamat berdaftar pertubuhan',
            controller: _address,
            maxLines: 3,
            errorText: _errors['address'],
          ),
          const SizedBox(height: 14),
          if (_people != null || _peopleFailed)
            _SetiausahaBox(
              name: _setiausaha?.name ?? '',
              tel: _setiausaha?.tel ?? '',
              email: _setiausaha?.email ?? '',
            ),
        ],
      ),
    );
  }

  Widget _pimpinanCard() {
    final people = _people;
    final query = _pimpinanQuery.trim().toLowerCase();
    final filtered = people == null
        ? const <LokalitiPerson>[]
        : query.isEmpty
        ? people
        : people
              .where(
                (person) => [
                  person.name,
                  person.roleName,
                  person.tel,
                  person.email,
                  person.statusLabel,
                ].join(' ').toLowerCase().contains(query),
              )
              .toList();
    final list = people == null && !_peopleFailed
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
        : _peopleFailed
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const InfoBanner(text: 'Gagal memuatkan senarai pimpinan.'),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: GhostButton(
                  label: 'Cuba Semula',
                  icon: Icons.refresh_rounded,
                  small: true,
                  onTap: _loadPeople,
                ),
              ),
            ],
          )
        : people == null || people.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Tiada pimpinan direkodkan untuk pertubuhan ini.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
          )
        : filtered.isEmpty
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Tiada pimpinan sepadan dengan carian.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < filtered.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _pimpinanRow(filtered[i]),
              ],
            ],
          );
    final searchBox = SearchBox(
      hint: 'Cari nama atau jawatan...',
      controller: _pimpinanSearch,
      onChanged: (value) => setState(() => _pimpinanQuery = value),
      trailing: _pimpinanQuery.isEmpty
          ? null
          : InkWell(
              onTap: () {
                _pimpinanSearch.clear();
                setState(() => _pimpinanQuery = '');
              },
              borderRadius: BorderRadius.circular(99),
              child: const Padding(
                padding: EdgeInsets.only(right: 12, left: 4),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: AppColors.faint,
                ),
              ),
            ),
    );
    return SectionCard(
      header: LayoutBuilder(
        builder: (context, constraints) {
          final title = Text('SENARAI PIMPINAN', style: T.micro);
          if (constraints.maxWidth < 480) {
            return Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: searchBox),
              ],
            );
          }
          final count = people == null
              ? null
              : Text(
                  query.isEmpty
                      ? '${people.length} pimpinan'
                      : '${filtered.length} / ${people.length} pimpinan',
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                );
          return Row(
            children: [
              Expanded(child: title),
              if (count != null) ...[count, const SizedBox(width: 14)],
              SizedBox(width: 260, child: searchBox),
            ],
          );
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: MiniStat(
                  label: 'TOTAL PIMPINAN',
                  value: '${_current.pimpinan}',
                  icon: Icons.manage_accounts_rounded,
                  tint: AppColors.infoSoft,
                  iconColor: AppColors.info,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: MiniStat(
                  label: 'TOTAL AHLI',
                  value: '${_current.ahli}',
                  icon: Icons.groups_rounded,
                  tint: AppColors.successSoft,
                  iconColor: AppColors.success,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          KeyedSubtree(key: _pimpinanPickerKey, child: _pimpinanPicker()),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.line),
          const SizedBox(height: 12),
          list,
        ],
      ),
    );
  }

  Widget _pimpinanPicker() {
    if (_poolLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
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
    }
    if (_poolFailed) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InfoBanner(text: 'Gagal memuatkan senarai jawatan dan ahli.'),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(
              label: 'Cuba Semula',
              icon: Icons.refresh_rounded,
              small: true,
              onTap: _loadPimpinanPool,
            ),
          ),
        ],
      );
    }
    final editing = _editingPerson;
    final editMode = editing != null;
    final roleOptions = _roleOptions;
    final canAdd = _roleId.isNotEmpty && _memberId.isNotEmpty;
    final jawatan = SearchPickerField(
      label: 'Jawatan',
      hint: roleOptions.isEmpty
          ? 'Tiada jawatan untuk jenis ini'
          : editMode
          ? 'Pilih jawatan'
          : 'Pilih jawatan kosong',
      searchHint: 'Cari jawatan...',
      value: _roleId,
      options: [
        for (final role in roleOptions)
          PickerOption(
            value: '${role.id}',
            label: _labelCase(role.name),
            detail: editing != null && role.id == editing.roleId
                ? 'Jawatan semasa'
                : 'Baki ${_fmtNum(_remainingFor(role))}',
          ),
      ],
      onChanged: (value) => setState(() {
        _roleId = value ?? '';
        _errors = Map.of(_errors)..remove('pimpinan');
      }),
    );
    final memberPickOptions = [
      for (final user in _memberOptions)
        PickerOption(value: '${user.id}', label: user.name, detail: user.mykad),
      if (editing != null &&
          !_memberOptions.any((user) => user.id == editing.userId))
        PickerOption(
          value: '${editing.userId}',
          label: editing.name.isEmpty ? 'Ahli' : editing.name,
          detail: editing.email.isNotEmpty ? editing.email : editing.tel,
        ),
    ];
    final ahli = SearchPickerField(
      label: 'Ahli',
      hint: memberPickOptions.isEmpty
          ? 'Tiada ahli AHLI tersedia'
          : 'Pilih ahli berdaftar',
      searchHint: 'Cari nama atau MyKad...',
      value: _memberId,
      options: memberPickOptions,
      onChanged: (value) => setState(() {
        _memberId = value ?? '';
        _errors = Map.of(_errors)..remove('pimpinan');
      }),
    );
    final actionLabel = editMode ? 'Ubah Pimpinan' : 'Tambah Pimpinan';
    final actionIcon = editMode
        ? Icons.edit_rounded
        : Icons.person_add_alt_1_rounded;
    final actionTap = canAdd
        ? (editMode ? _submitEditPimpinan : _addPick)
        : null;
    final addButton = GhostButton(
      label: actionLabel,
      icon: actionIcon,
      small: true,
      onTap: actionTap,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                editMode
                    ? 'Ubah pimpinan: ${editing.name.isEmpty ? 'Ahli' : editing.name}. '
                          'Pilih jawatan atau ahli baharu, kemudian tekan Ubah Pimpinan.'
                    : 'Tambah pimpinan: pilih ahli berdaftar (AHLI) untuk memegang '
                          'jawatan kosong di pertubuhan ini.',
                style: T.bodySm.copyWith(
                  fontSize: 11,
                  color: AppColors.muted,
                  height: 1.45,
                ),
              ),
            ),
            if (editMode) ...[
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: LinkText(
                  label: 'Batal',
                  color: AppColors.muted,
                  underline: true,
                  onTap: _cancelEditPimpinan,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 620) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  jawatan,
                  const SizedBox(height: 14),
                  ahli,
                  const SizedBox(height: 14),
                  GhostButton(
                    label: actionLabel,
                    icon: actionIcon,
                    expand: true,
                    small: true,
                    onTap: actionTap,
                  ),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 4, child: jawatan),
                const SizedBox(width: 12),
                Expanded(flex: 5, child: ahli),
                const SizedBox(width: 12),
                addButton,
              ],
            );
          },
        ),
        if (_errors['pimpinan'] != null) ...[
          const SizedBox(height: 8),
          Text(
            _errors['pimpinan']!,
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.danger),
          ),
        ],
        if (_picks.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'AKAN DITAMBAH SELEPAS SIMPAN',
            style: T.label.copyWith(
              fontSize: 10,
              letterSpacing: 0.6,
              color: AppColors.faint,
            ),
          ),
          for (var i = 0; i < _picks.length; i++) _stagedPickRow(i),
        ],
      ],
    );
  }

  Widget _stagedPickRow(int index) {
    final entry = _picks[index];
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
                  entry.person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  entry.person.mykad.isEmpty
                      ? entry.person.email
                      : entry.person.mykad,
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
          StatusChip(
            label: _labelCase(entry.role.name),
            tone: StatusTone.violet,
            showDot: false,
          ),
          IconButton(
            onPressed: () => _removePick(index),
            icon: const Icon(
              Icons.close_rounded,
              size: 16,
              color: AppColors.muted,
            ),
            visualDensity: VisualDensity.compact,
            tooltip: 'Buang pimpinan',
          ),
        ],
      ),
    );
  }

  Widget _pimpinanRow(LokalitiPerson person) {
    final active = person.status == 'ACTIVE';
    final name = person.name.isEmpty ? 'Ahli' : person.name;
    final chips = Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusChip(
          label: person.roleName.isEmpty ? 'AHLI' : person.roleName,
          tone: StatusTone.violet,
          showDot: false,
        ),
        if (!active)
          StatusChip(
            label: person.statusLabel,
            tone: person.status == 'WAITING'
                ? StatusTone.warning
                : StatusTone.neutral,
            showDot: false,
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InitialsAvatar(name: name, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InkWell(
                            onTap: () => _beginEditPimpinan(person),
                            borderRadius: BorderRadius.circular(6),
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: T.label.copyWith(
                                fontSize: 12,
                                color: AppColors.info,
                                decoration: TextDecoration.underline,
                                decorationColor: AppColors.info,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          chips,
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _pimpinanContactLine(
                  Icons.call_outlined,
                  'No. telefon',
                  person.tel,
                ),
                const SizedBox(height: 3),
                _pimpinanContactLine(
                  Icons.mail_outline_rounded,
                  'E-mel',
                  person.email,
                ),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              InitialsAvatar(name: name, size: 34),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: InkWell(
                  onTap: () => _beginEditPimpinan(person),
                  borderRadius: BorderRadius.circular(6),
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 12,
                      color: AppColors.info,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.info,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _pimpinanContactCell('No. telefon', person.tel),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 3,
                child: _pimpinanContactCell('E-mel', person.email),
              ),
              const SizedBox(width: 12),
              chips,
            ],
          );
        },
      ),
    );
  }

  Widget _pimpinanContactCell(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: T.label.copyWith(
            fontSize: 8.5,
            letterSpacing: 0.6,
            color: AppColors.faint,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value.isEmpty ? '-' : value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: T.bodySm.copyWith(fontSize: 11, color: AppColors.ink),
        ),
      ],
    );
  }

  Widget _pimpinanContactLine(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 13, color: AppColors.faint),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.ink),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Kegiatan Pertubuhan (col12)
  // ---------------------------------------------------------------------------

  List<ActivityInfo> get _kegiatanAktiviti => (_kegiatan ?? const [])
      .where((a) => !_mesyuaratTypeIds.contains(a.type))
      .toList();

  List<ActivityInfo> get _kegiatanMesyuarat => (_kegiatan ?? const [])
      .where((a) => _mesyuaratTypeIds.contains(a.type))
      .toList();

  Widget _kegiatanCard() {
    final aduan = _aduanKegiatan ?? const <AduanInfo>[];
    return SectionCard(
      title: 'Kegiatan Pertubuhan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _kegiatanTab('Aktiviti', 'Aktiviti', _kegiatanAktiviti.length),
              _kegiatanTab('Mesyuarat', 'Mesyuarat', _kegiatanMesyuarat.length),
              _kegiatanTab('Aduan', 'Aduan', aduan.length),
            ],
          ),
          const SizedBox(height: 16),
          if (_kegiatan == null && !_kegiatanFailed)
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
          else if (_kegiatanFailed)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const InfoBanner(
                  text: 'Gagal memuatkan senarai kegiatan pertubuhan.',
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GhostButton(
                    label: 'Cuba Semula',
                    icon: Icons.refresh_rounded,
                    small: true,
                    onTap: _loadKegiatan,
                  ),
                ),
              ],
            )
          else if (_tab == 'Aktiviti')
            _kegiatanTable(
              items: _kegiatanAktiviti,
              emptyText: 'Tiada aktiviti direkodkan untuk pertubuhan ini.',
            )
          else if (_tab == 'Mesyuarat')
            _kegiatanTable(
              items: _kegiatanMesyuarat,
              emptyText: 'Tiada mesyuarat direkodkan untuk pertubuhan ini.',
            )
          else
            _aduanKegiatanTable(aduan),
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

  Widget _kegiatanTable({
    required List<ActivityInfo> items,
    required String emptyText,
  }) {
    if (items.isEmpty) return _emptyRow(emptyText);
    return SimpleTable(
      columns: const [
        TableCol('Rujukan', flex: 2),
        TableCol('Aktiviti', flex: 4),
        TableCol('Tarikh', flex: 2),
        TableCol('Hadir', flex: 2, align: TextAlign.right),
      ],
      rows: [for (final activity in items) _kegiatanRow(activity)],
    );
  }

  List<Widget> _kegiatanRow(ActivityInfo activity) {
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
        textAlign: TextAlign.right,
        style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
      ),
    ];
  }

  Future<void> _openActivityDetail(ActivityInfo activity) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ActivityEditPage(activity: activity)),
    );
    if (changed == true && mounted) {
      _loadKegiatan();
    }
  }

  Widget _aduanKegiatanTable(List<AduanInfo> aduan) {
    if (aduan.isEmpty) {
      return _emptyRow('Tiada aduan daripada ahli pertubuhan ini.');
    }
    return SimpleTable(
      columns: const [
        TableCol('Rujukan', flex: 3),
        TableCol('Aduan', flex: 4),
        TableCol('Pengadu', flex: 3),
        TableCol('Tarikh', flex: 2),
        TableCol('Status', flex: 2, align: TextAlign.right),
      ],
      rows: [
        for (final item in aduan)
          [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: () => _openAduanDetail(item),
                  borderRadius: BorderRadius.circular(6),
                  child: Text(
                    item.refNo,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: AppColors.info,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.info,
                    ),
                  ),
                ),
                if (item.typeLabel.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  StatusChip(
                    label: item.typeLabel,
                    tone: StatusTone.violet,
                    showDot: false,
                  ),
                ],
              ],
            ),
            Text(
              item.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.label.copyWith(
                fontSize: 12.5,
                color: AppColors.ink,
                height: 1.35,
              ),
            ),
            Text(
              item.complainant.isEmpty ? '—' : item.complainant,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.inkSoft,
              ),
            ),
            Text(
              item.dateLabel,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.inkSoft,
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: StatusChip(
                label: item.statusLabel,
                tone: item.status == 'COMPLETED'
                    ? StatusTone.success
                    : (item.status == 'ON PROGRESS'
                          ? StatusTone.info
                          : StatusTone.warning),
                showDot: false,
              ),
            ),
          ],
      ],
    );
  }

  Future<void> _openAduanDetail(AduanInfo item) {
    return showAppDialog<void>(
      context,
      title: item.title,
      subtitle: '${item.refNo} · ${item.dateLabel}',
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
                  value: item.complainant.isEmpty ? '—' : item.complainant,
                ),
                KeyValue(
                  label: 'Pegawai bertugas',
                  value: item.officer.isEmpty
                      ? 'Belum ditugaskan'
                      : item.officer,
                ),
                KeyValue(
                  label: 'Kategori',
                  value: item.typeLabel,
                  trailing: StatusChip(
                    label: item.typeLabel,
                    tone: StatusTone.violet,
                    showDot: false,
                  ),
                ),
                KeyValue(
                  label: 'Keutamaan',
                  value: item.urgencyLabel,
                  trailing: StatusChip(
                    label: item.urgencyLabel,
                    showDot: false,
                  ),
                ),
                KeyValue(
                  label: 'Status',
                  value: item.statusLabel,
                  trailing: StatusChip(label: item.statusLabel, showDot: false),
                ),
              ],
            ),
          ),
          if (item.note.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('BUTIRAN ADUAN', style: T.micro.copyWith(fontSize: 9)),
            const SizedBox(height: 8),
            Text(
              item.note.trim(),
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

class _PimpinanEntry {
  const _PimpinanEntry({required this.person, required this.role});

  final LiveUser person;
  final RoleInfo role;
}

class _SetiausahaBox extends StatelessWidget {
  const _SetiausahaBox({this.name = '', this.tel = '', this.email = ''});

  final String name;
  final String tel;
  final String email;

  @override
  Widget build(BuildContext context) {
    if (name.trim().isEmpty) {
      return const InfoBanner(
        text: 'TIADA SETIAUSAHA, SILA DAFTAR',
        tone: StatusTone.danger,
        icon: Icons.person_off_outlined,
      );
    }
    final contact = [
      if (tel.trim().isNotEmpty) tel.trim(),
      if (email.trim().isNotEmpty) email.trim(),
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: AppColors.brandTint,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          InitialsAvatar(name: name, size: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SETIAUSAHA',
                  style: T.label.copyWith(
                    fontSize: 10,
                    letterSpacing: 0.9,
                    color: AppColors.faint,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  name,
                  style: T.bodySm.copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                if (contact.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    contact,
                    style: T.bodySm.copyWith(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PertubuhanCreatePage extends StatefulWidget {
  const PertubuhanCreatePage({
    super.key,
    required this.all,
    required this.types,
    required this.onClose,
    required this.onCreated,
  });

  final List<LokalitiInfo> all;
  final List<LokalitiTypeInfo> types;
  final VoidCallback onClose;
  final VoidCallback onCreated;

  @override
  State<PertubuhanCreatePage> createState() => _PertubuhanCreatePageState();
}

class _PertubuhanCreatePageState extends State<PertubuhanCreatePage> {
  final _rosRef = TextEditingController();
  final _name = TextEditingController();
  final _name2 = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  String _typeId = '';
  Map<int, String> _levelIds = {};
  late final TextEditingController _defaultNasionalName = TextEditingController(
    text: _defaultNasional?.name ?? '',
  );
  Map<String, String> _errors = const {};

  List<RoleInfo> _roles = const [];
  List<LiveUser> _ahliPool = const [];
  bool _poolLoading = false;
  bool _poolFailed = false;
  String _setiausahaId = '';
  final _financeKey = GlobalKey<FinanceAccountFormState>();

  @override
  void initState() {
    super.initState();
    _loadPool();
  }

  @override
  void dispose() {
    _rosRef.dispose();
    _name.dispose();
    _name2.dispose();
    _tel.dispose();
    _email.dispose();
    _address.dispose();
    _defaultNasionalName.dispose();
    super.dispose();
  }

  Future<void> _loadPool() async {
    if (!AppSession.instance.isLive) {
      setState(() => _poolFailed = true);
      return;
    }
    setState(() {
      _poolLoading = true;
      _poolFailed = false;
    });
    try {
      final roles = await Api.roles();
      final users = await Api.freeAhli();
      if (!mounted) return;
      final roleList = roles.toList()..sort((a, b) => a.id.compareTo(b.id));
      final pool = users.toList()..sort((a, b) => a.name.compareTo(b.name));
      setState(() {
        _roles = roleList;
        _ahliPool = pool;
        _poolLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _poolLoading = false;
        _poolFailed = true;
      });
    }
  }

  LiveUser? get _setiausahaUser {
    for (final user in _ahliPool) {
      if ('${user.id}' == _setiausahaId) return user;
    }
    return null;
  }

  RoleInfo? get _setiausahaRole {
    final typeId = int.tryParse(_typeId) ?? 0;
    if (typeId == 0) return null;
    for (final role in _roles) {
      if (role.lokalitiType == typeId &&
          role.name.toUpperCase().startsWith('SETIAUSAHA')) {
        return role;
      }
    }
    return null;
  }

  List<LokalitiTypeInfo> get _orderedTypes {
    final types = [...widget.types]
      ..removeWhere((type) => _rankOf(type.name) == 0)
      ..sort((a, b) {
        final byRank = _rankOf(a.name).compareTo(_rankOf(b.name));
        return byRank != 0 ? byRank : a.id.compareTo(b.id);
      });
    return types;
  }

  LokalitiTypeInfo? get _selectedType {
    for (final type in widget.types) {
      if ('${type.id}' == _typeId) return type;
    }
    return null;
  }

  int get _selectedRank =>
      _selectedType == null ? -1 : _rankOf(_selectedType!.name);

  LokalitiInfo? get _defaultNasional {
    for (final row in widget.all) {
      if (row.typeName.toUpperCase() == 'NASIONAL') return row;
    }
    return null;
  }

  List<LokalitiInfo> _levelOptions(int rank) {
    final under = rank > 0 ? (_levelIds[rank - 1] ?? '') : '';
    final options =
        widget.all
            .where(
              (row) =>
                  _rankOf(row.typeName) == rank &&
                  (under.isEmpty || '${row.parentId}' == under),
            )
            .toList()
          ..sort((a, b) => a.name.compareTo(b.name));
    return options;
  }

  String get _parentPick {
    final rank = _selectedRank;
    if (rank < 0) return '';
    if (rank == 0) return '${_defaultNasional?.id ?? 0}';
    return _levelIds[rank - 1] ?? '';
  }

  void _setLevel(int rank, String? value) {
    final next = Map.of(_levelIds);
    if ((value ?? '').isEmpty) {
      next.remove(rank);
    } else {
      next[rank] = value!;
    }
    final byId = {for (final row in widget.all) row.id: row};
    for (var level = rank + 1; level < _levels.length; level++) {
      final id = next[level];
      if (id == null) continue;
      final row = byId[int.tryParse(id)];
      final parent = next[level - 1];
      if (row == null ||
          parent == null ||
          parent.isEmpty ||
          '${row.parentId}' != parent) {
        next.remove(level);
      }
    }
    setState(() {
      _levelIds = next;
      _errors = Map.of(_errors)..remove('parent');
    });
  }

  void _onTypeChanged(String? value) {
    if ((value ?? '') == _typeId) return;
    setState(() {
      _typeId = value ?? '';
      _levelIds = {};
      _errors = Map.of(_errors)
        ..remove('type')
        ..remove('parent');
    });
  }

  Map<String, String> _validate() {
    final errors = <String, String>{};
    if (_name.text.trim().length < 3) {
      errors['name'] = 'Masukkan nama pertubuhan (minimum 3 aksara).';
    }
    if (_name2.text.trim().length > 50) {
      errors['name2'] = 'Nama pendek terlalu panjang.';
    }
    if (_selectedType == null) {
      errors['type'] = 'Pilih jenis pertubuhan.';
    } else if (_selectedRank > 0 && _parentPick.isEmpty) {
      errors['parent'] = 'Pilih induk pertubuhan.';
    }
    final email = _email.text.trim();
    if (email.isNotEmpty &&
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      errors['email'] = 'Format e-mel tidak sah.';
    }
    final tel = _tel.text.trim();
    if (tel.isNotEmpty && !RegExp(r'^[0-9+\-\s]{7,20}$').hasMatch(tel)) {
      errors['tel'] = 'Format nombor telefon tidak sah.';
    }
    if (_address.text.trim().length > 255) {
      errors['address'] = 'Alamat terlalu panjang.';
    }
    final accountError = _financeKey.currentState?.validate();
    if (accountError != null) errors['accounts'] = accountError;
    return errors;
  }

  Future<void> _save() async {
    final errors = _validate();
    if (_setiausahaUser != null && _setiausahaRole == null) {
      errors['setiausaha'] = 'Jenis pertubuhan ini tiada jawatan Setiausaha.';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    final user = AppSession.instance.user?.id ?? 0;
    if (user <= 0) {
      showAppSnack(
        context,
        'Sesi telah tamat. Sila log masuk semula.',
        error: true,
      );
      return;
    }
    final name = _name.text.trim().toUpperCase();
    final formKey = GlobalKey<_PasswordActionFormState>();
    final done = await showAppDialog<bool>(
      context,
      title: 'Daftar Pertubuhan Baru',
      subtitle: name,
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
        note: 'Pengesahan kata laluan diperlukan untuk mendaftarkan pertubuhan baharu.',
        action: (password) async {
          await Api.createLokaliti(
            user: user,
            name: name,
            name2: _name2.text.trim().toUpperCase(),
            type: int.tryParse(_typeId) ?? 0,
            parent: _selectedRank > 0
                ? int.tryParse(_parentPick) ?? 0
                : _defaultNasional?.id ?? 0,
            rosRef: _rosRef.text.trim().toUpperCase(),
            tel: e164Phone(_tel.text),
            email: _email.text.trim(),
            address: _address.text.trim(),
            password: password,
            pimpinan: [
              if (_setiausahaUser != null && _setiausahaRole != null)
                PimpinanPick(
                  user: _setiausahaUser!.id,
                  role: _setiausahaRole!.id,
                ),
            ],
            accounts: _financeKey.currentState?.accounts() ?? const [],
          );
        },
      ),
    );
    if (done == true && mounted) {
      showAppSnack(context, 'Pertubuhan baharu didaftarkan: $name.');
      widget.onCreated();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Pertubuhan · Daftar Baru',
          title: 'Daftar Pertubuhan Baru',
          subtitle: 'Daftarkan pertubuhan baharu dalam rangkaian pertubuhan.',
          actions: [
            GhostButton(
              label: 'Kembali',
              icon: Icons.arrow_back_rounded,
              onTap: widget.onClose,
            ),
            PrimaryButton(
              label: 'Simpan',
              icon: Icons.save_rounded,
              onTap: _save,
            ),
          ],
        ),
        const SizedBox(height: 20),
        ResponsiveSplit(
          breakpoint: 900,
          firstFlex: 7,
          secondFlex: 5,
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_formCard()],
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _rangkaianCard(),
              const SizedBox(height: 18),
              _financeCard(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _financeCard() {
    return SectionCard(
      title: 'Maklumat Kewangan',
      child: FinanceAccountForm(
        key: _financeKey,
        includeCash: true,
        errorText: _errors['accounts'],
        onChanged: () {
          if (_errors.containsKey('accounts')) {
            setState(() => _errors = Map.of(_errors)..remove('accounts'));
          }
        },
      ),
    );
  }

  Widget _rangkaianCard() {
    return SectionCard(
      title: 'Hierarki Pertubuhan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _TypeRadioField(
            types: _orderedTypes,
            value: _typeId,
            errorText: _errors['type'],
            onChanged: _onTypeChanged,
          ),
          if (_selectedType != null) ...[
            const SizedBox(height: 14),
            ..._selectionFields(),
          ],
        ],
      ),
    );
  }

  List<Widget> _selectionFields() {
    final rank = _selectedRank;
    if (rank < 0 || rank >= _levels.length) return const [];
    if (rank == 0) {
      return [
        AppTextField(
          label: 'Nasional',
          hint: 'Tiada pertubuhan NASIONAL',
          controller: _defaultNasionalName,
          enabled: false,
        ),
      ];
    }
    final fields = <Widget>[];
    final parentRank = rank - 1;
    for (var level = parentRank; level >= 0; level--) {
      final label = _labelCase(_levels[level]);
      final options = _levelOptions(level);
      if (fields.isNotEmpty) fields.add(const SizedBox(height: 12));
      fields.add(
        SearchPickerField(
          label: label,
          hint: options.isEmpty
              ? 'Tiada pertubuhan direkodkan'
              : 'Pilih $label',
          searchHint: 'Cari pertubuhan...',
          value: _levelIds[level] ?? '',
          enabled: options.isNotEmpty,
          options: [
            for (final row in options)
              PickerOption(
                value: '${row.id}',
                label: row.shortName,
                detail: row.rosRef,
              ),
          ],
          errorText: level == parentRank ? _errors['parent'] : null,
          onChanged: (value) => _setLevel(level, value),
        ),
      );
    }
    return fields;
  }

  Widget _formCard() {
    return SectionCard(
      title: 'Maklumat Pertubuhan',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: 'Nama pertubuhan',
            hint: 'AMANAH KAWASAN MASJID TANAH',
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
              final ros = AppTextField(
                label: 'ROS No. Pendaftaran',
                hint: 'PPM-XXX-XX-XXXXXXXX',
                controller: _rosRef,
                inputFormatters: const [UpperCaseTextFormatter()],
                errorText: _errors['ros_ref'],
              );
              final short = AppTextField(
                label: 'Nama pendek',
                hint: 'Contoh: AMANAH MASJID TANAH',
                controller: _name2,
                inputFormatters: const [UpperCaseTextFormatter()],
                errorText: _errors['name2'],
                onChanged: (_) {
                  if (_errors.containsKey('name2')) {
                    setState(() => _errors = Map.of(_errors)..remove('name2'));
                  }
                },
              );
              if (constraints.maxWidth < 460) {
                return Column(
                  children: [ros, const SizedBox(height: 14), short],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: ros),
                  const SizedBox(width: 12),
                  Expanded(child: short),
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
              );
              final email = AppTextField(
                label: 'E-mel',
                hint: 'youremail@gmail.com',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                errorText: _errors['email'],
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
            hint: 'Alamat berdaftar pertubuhan',
            controller: _address,
            maxLines: 3,
            errorText: _errors['address'],
          ),
          const SizedBox(height: 14),
          _setiausahaSection(),
          const SizedBox(height: 14),
          const InfoBanner(
            text:
                'Isi ROS secara manual mengikut sijil pendaftaran ROS. '
                'Hantar borang dengan butang Simpan di atas.',
          ),
        ],
      ),
    );
  }

  Widget _setiausahaSection() {
    final selected = _setiausahaUser;
    Widget picker;
    if (_poolLoading) {
      picker = const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              color: AppColors.brand,
            ),
          ),
        ),
      );
    } else if (_poolFailed) {
      picker = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InfoBanner(
            text: 'Gagal memuatkan senarai ahli untuk setiausaha.',
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(
              label: 'Cuba Semula',
              icon: Icons.refresh_rounded,
              small: true,
              onTap: _loadPool,
            ),
          ),
        ],
      );
    } else {
      picker = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SearchPickerField(
            label: 'Setiausaha',
            hint: _ahliPool.isEmpty
                ? 'Tiada ahli AHLI bebas jawatan'
                : 'Pilih ahli AHLI',
            searchHint: 'Cari nama atau MyKad...',
            value: _setiausahaId,
            errorText: _errors['setiausaha'],
            options: [
              for (final user in _ahliPool)
                PickerOption(
                  value: '${user.id}',
                  label: user.name,
                  detail: user.mykad.isEmpty ? user.email : user.mykad,
                ),
            ],
            onChanged: (value) => setState(() {
              _setiausahaId = value ?? '';
              _errors = Map.of(_errors)..remove('setiausaha');
            }),
          ),
          if (_typeId.isNotEmpty && _setiausahaRole == null) ...[
            const SizedBox(height: 8),
            Text(
              'Jenis pertubuhan ini tiada jawatan Setiausaha.',
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.danger),
            ),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        picker,
        const SizedBox(height: 12),
        _SetiausahaBox(
          name: selected?.name ?? '',
          tel: selected?.tel ?? '',
          email: selected?.email ?? '',
        ),
      ],
    );
  }
}
