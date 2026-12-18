import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/activity_report_pdf.dart';
import '../../utils/file_download.dart';
import '../../utils/public_links.dart';
import '../../utils/web_compat.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/member_avatar.dart';
import '../../widgets/qr_view.dart';

class ActivityEditPage extends StatefulWidget {
  const ActivityEditPage({
    super.key,
    this.activity,
    this.embedded = false,
    this.onDone,
    this.group = 'AKTIVITI',
  });

  final ActivityInfo? activity;
  final bool embedded;
  final ValueChanged<bool>? onDone;
  final String group;

  @override
  State<ActivityEditPage> createState() => _ActivityEditPageState();
}

class _ActivityEditPageState extends State<ActivityEditPage> {
  final _name = TextEditingController();
  final _venue = TextEditingController();
  final _gmap = TextEditingController();
  final _fees = TextEditingController(text: '0.00');

  DateTime? _startAt;
  DateTime? _endAt;
  String _type = '';
  String _status = 'WAITING';
  int _lokalitiId = 0;

  List<ActivityTypeInfo> _activityTypes = const [];
  List<LokalitiInfo> _lokaliti = const [];
  List<LiveUser>? _members;
  Map<String, String> _errors = const {};
  String? _banner;
  String _photo = '';
  int _hadir = 0;
  List<ActivityAttendee> _attendees = const [];
  List<ActivityAgendaInfo> _agendas = const [];
  List<ActivityMeetingPerwakilanInfo> _meetingPerwakilan = const [];
  List<ActivityDocumentInfo> _documents = const [];
  bool _documentsEnabled = false;
  String _meetingTab = 'PERWAKILAN';
  bool _uploadingDoc = false;
  List<PickedFileData> _pendingDocuments = const [];
  List<ActivityAgendaInfo> _templateAgendas = const [];
  Map<int, List<ActivityMeetingCandidateInfo>> _pendingAgendaPerwakilan =
      const {};
  bool _templateAgendaLoading = false;
  int _templateAgendaRequest = 0;
  List<LokalitiPerson>? _pimpinanLokaliti;
  bool _pimpinanFailed = false;
  bool _saving = false;
  bool _deleting = false;
  bool _uploadingBanner = false;
  bool _downloadingPdf = false;

  bool get _isNew => widget.activity == null;
  String get _group {
    final typeGroup = widget.activity?.typeGroup ?? '';
    return typeGroup.isNotEmpty ? typeGroup.toUpperCase() : widget.group;
  }

  bool get _isMesyuarat => _group == 'MESYUARAT';
  String get _noun => _isMesyuarat ? 'Mesyuarat' : 'Aktiviti';
  String get _nounLower => _isMesyuarat ? 'mesyuarat' : 'aktiviti';

  bool get _canManage {
    final type = AppSession.instance.user?.type ?? '';
    return const ['ADMIN', 'MANAGER', 'STAFF'].contains(type);
  }

  bool get _readOnly => !_canManage;

  int? get _selectedDayCalmdown {
    final typeId = int.tryParse(_type) ?? 0;
    for (final item in _activityTypes) {
      if (item.id == typeId) return item.dayCalmdown;
    }
    return null;
  }

  DateTime get _minStartDate {
    final now = DateTime.now();
    final days = _selectedDayCalmdown ?? 0;
    return DateTime(now.year, now.month, now.day + days);
  }

  bool get _shouldEnforceCalmdown {
    if (_isNew) return true;
    final a = widget.activity!;
    if (_type != a.type) return true;
    final original = DateTime.tryParse(a.dateStart);
    final current = _startAt;
    if (current == null || original == null) return false;
    return current.year != original.year ||
        current.month != original.month ||
        current.day != original.day ||
        current.hour != original.hour ||
        current.minute != original.minute;
  }

  String _formatDay(DateTime d) => '${d.day}/${d.month}/${d.year}';

  String get _selectedLokalitiShortName {
    for (final item in _lokaliti) {
      if (item.id == _lokalitiId) return item.shortName;
    }
    return '';
  }

  bool _isPimpinanRole(String roleName) {
    final role = roleName.trim();
    if (role.isEmpty) return false;
    return !role.toLowerCase().startsWith('ahli');
  }

  List<ActivityMeetingPerwakilanInfo> get _visiblePerwakilan {
    final stored = <ActivityMeetingPerwakilanInfo>[
      if (!_isNew) ..._meetingPerwakilan,
    ];
    if (_isNew && _lokalitiId > 0) {
      final org = _selectedLokalitiShortName;
      final picked = <int>{};
      for (final picks in _pendingAgendaPerwakilan.values) {
        for (final person in picks) {
          if (!picked.add(person.id)) continue;
          stored.add(
            ActivityMeetingPerwakilanInfo(
              id: 0,
              activity: 0,
              lokaliti: _lokalitiId,
              people: person.id,
              name: person.name,
              mykad: person.mykad,
              tel: person.tel,
              email: person.email,
              avatar: person.avatar,
              faceRegisteredAt: person.faceRegisteredAt,
              lokalitiName: org,
              lokalitiNameFull: org,
              roleName: person.roleName,
              source: _isPimpinanRole(person.roleName) ? 'PIMPINAN' : 'AHLI',
            ),
          );
        }
      }
    }
    if (_lokalitiId <= 0) return stored;
    final org = _selectedLokalitiShortName;
    final knownPeople = {for (final rep in stored) rep.people};
    final pimpinan = <ActivityMeetingPerwakilanInfo>[];
    for (final person in (_pimpinanLokaliti ?? const <LokalitiPerson>[])) {
      if (person.status != 'ACTIVE') continue;
      final role = person.roleName.trim();
      if (role.toLowerCase().startsWith('ahli')) continue;
      if (knownPeople.contains(person.userId)) continue;
      pimpinan.add(
        ActivityMeetingPerwakilanInfo(
          id: -person.userId,
          activity: 0,
          lokaliti: _lokalitiId,
          people: person.userId,
          name: person.name,
          tel: person.tel,
          email: person.email,
          lokalitiName: org,
          lokalitiNameFull: org,
          roleName: role,
          source: 'PIMPINAN',
        ),
      );
    }
    return [...pimpinan, ...stored];
  }

  int get _documentsCount =>
      _isNew ? _pendingDocuments.length : _documents.length;

  List<PickerOption> get _typeOptions {
    final hasGroup = _activityTypes.any((item) => item.group.isNotEmpty);
    final items = hasGroup
        ? _activityTypes.where((item) => item.group.toUpperCase() == _group)
        : _activityTypes;
    final options = [
      for (final item in items)
        PickerOption(value: '${item.id}', label: item.name, detail: item.iso),
    ];
    if (_type.isNotEmpty && !options.any((option) => option.value == _type)) {
      for (final item in _activityTypes) {
        if ('${item.id}' == _type) {
          options.insert(
            0,
            PickerOption(value: _type, label: item.name, detail: item.iso),
          );
          break;
        }
      }
    }
    return options;
  }

  String? _lokalitiTypeFor(String typeId) {
    if (!_isMesyuarat) return null;
    final id = int.tryParse(typeId) ?? 0;
    ActivityTypeInfo? selected;
    for (final item in _activityTypes) {
      if (item.id == id) {
        selected = item;
        break;
      }
    }
    if (selected == null) return null;
    final name = selected.name.toUpperCase();
    final iso = selected.iso.toUpperCase();
    if (name.contains('NASIONAL') || iso.endsWith('NS')) return 'NASIONAL';
    if (name.contains('NEGERI') || iso.endsWith('TN')) return 'NEGERI';
    if (name.contains('KAWASAN') || iso.endsWith('TK')) return 'KAWASAN';
    if (name.contains('CAWANGAN') || iso.endsWith('TC')) return 'CAWANGAN';
    return null;
  }

  LokalitiInfo? _lokalitiById(int id) {
    if (id <= 0) return null;
    for (final item in _lokaliti) {
      if (item.id == id) return item;
    }
    return null;
  }

  List<PickerOption> get _lokalitiOptions {
    final required = _lokalitiTypeFor(_type);
    PickerOption optionFor(LokalitiInfo item) => PickerOption(
      value: '${item.id}',
      label: item.shortName,
      detail: item.typeName,
    );
    final options = [
      for (final item in _lokaliti)
        if (required == null || item.typeName.toUpperCase() == required)
          optionFor(item),
    ];
    if (_lokalitiId > 0 &&
        !options.any((option) => option.value == '$_lokalitiId')) {
      final current = _lokalitiById(_lokalitiId);
      if (current != null) options.insert(0, optionFor(current));
    }
    return options;
  }

  @override
  void initState() {
    super.initState();
    final a = widget.activity;
    if (a != null) {
      _name.text = a.name;
      _venue.text = a.venue;
      _gmap.text = a.gmap;
      _fees.text = a.fees.toStringAsFixed(2);
      _type = a.type;
      _status = kActivityStatuses.contains(a.status) ? a.status : 'WAITING';
      _lokalitiId = a.locality;
      _photo = a.photo;
      _startAt = DateTime.tryParse(a.dateStart);
      _endAt = DateTime.tryParse(a.dateEnd);
      _hadir = a.hadir;
      _attendees = a.attendees;
      _agendas = a.agendas;
      _meetingPerwakilan = a.perwakilan;
      _documents = a.documents;
      _documentsEnabled = a.documentsEnabled;
      _loadAttendees();
    }
    _loadLokaliti();
    _loadActivityTypes();
    if (_lokalitiId > 0) _loadPimpinanLokaliti();
  }

  @override
  void dispose() {
    _name.dispose();
    _venue.dispose();
    _gmap.dispose();
    _fees.dispose();
    super.dispose();
  }

  Future<void> _loadLokaliti() async {
    try {
      final list = await Api.lokaliti(user: AppSession.instance.user?.id);
      if (!mounted) return;
      setState(() => _lokaliti = list);
    } catch (_) {
      // Lokaliti picker stays empty; saving reports the error.
    }
  }

  Future<void> _loadActivityTypes() async {
    try {
      final list = await Api.activityTypes();
      if (!mounted) return;
      setState(() => _activityTypes = list);
    } catch (_) {
      // Jenis picker stays empty; saving without a type reports the error.
    }
  }

  Future<void> _loadTemplateAgendas() async {
    if (!_isNew || !_isMesyuarat) return;
    final requestId = ++_templateAgendaRequest;
    final typeId = int.tryParse(_type) ?? 0;
    final localityId = _lokalitiId;
    if (typeId <= 0 || localityId <= 0) {
      if (!mounted) return;
      setState(() {
        _templateAgendas = const [];
        _pendingAgendaPerwakilan = const {};
        _templateAgendaLoading = false;
      });
      return;
    }
    setState(() => _templateAgendaLoading = true);
    try {
      final list = await Api.activityAgendaTemplates(
        type: typeId,
        locality: localityId,
      );
      if (!mounted || requestId != _templateAgendaRequest) return;
      final validIds = {for (final agenda in list) agenda.agenda};
      setState(() {
        _templateAgendas = list;
        _pendingAgendaPerwakilan = {
          for (final entry in _pendingAgendaPerwakilan.entries)
            if (validIds.contains(entry.key)) entry.key: entry.value,
        };
        _templateAgendaLoading = false;
      });
    } catch (_) {
      if (!mounted || requestId != _templateAgendaRequest) return;
      setState(() {
        _templateAgendas = const [];
        _pendingAgendaPerwakilan = const {};
        _templateAgendaLoading = false;
      });
    }
  }

  Future<void> _loadPimpinanLokaliti() async {
    final id = _lokalitiId;
    if (id <= 0) {
      setState(() {
        _pimpinanLokaliti = null;
        _pimpinanFailed = false;
      });
      return;
    }
    setState(() {
      _pimpinanLokaliti = null;
      _pimpinanFailed = false;
    });
    try {
      final detail = await Api.lokalitiDetail(id);
      if (!mounted || _lokalitiId != id) return;
      setState(() => _pimpinanLokaliti = detail.people);
    } catch (_) {
      if (!mounted || _lokalitiId != id) return;
      setState(() => _pimpinanFailed = true);
    }
  }

  Future<void> _loadAttendees() async {
    final activity = widget.activity;
    final user = AppSession.instance.user;
    if (activity == null || user == null) return;
    try {
      final fresh = await Api.activity(activity.id, user: user.id);
      if (!mounted) return;
      setState(() {
        _hadir = fresh.hadir;
        _attendees = fresh.attendees;
        _agendas = fresh.agendas;
        _meetingPerwakilan = fresh.perwakilan;
        _documents = fresh.documents;
        _documentsEnabled = fresh.documentsEnabled;
      });
    } catch (_) {
      // Keep the count from the listing; the list stays as it was.
    }
  }

  Future<bool> _ensureActiveMembers() async {
    if (_members != null) return true;
    try {
      final list = await Api.users();
      if (!mounted) return false;
      _members = [
        for (final member in list)
          if (member.status == 'ACTIVE') member,
      ];
      return true;
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Senarai ahli tidak dapat dimuatkan.',
          error: true,
        );
      }
      return false;
    }
  }

  Future<PickedFileResult> _pickBannerData() => pickFileData(
    accept: 'image/png,image/jpeg,image/webp',
    maxBytes: 3 * 1024 * 1024,
  );

  Future<void> _uploadBanner() async {
    final user = AppSession.instance.user;
    if (user == null || _uploadingBanner) return;
    final picked = await _pickBannerData();
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz imej melebihi 3MB.', error: true);
      return;
    }
    final data = picked.file?.dataUrl;
    if (data == null) return;
    setState(() => _uploadingBanner = true);
    try {
      final photo = await Api.uploadActivityBanner(user: user.id, data: data);
      if (!mounted) return;
      setState(() {
        _photo = photo;
        _uploadingBanner = false;
      });
      showAppSnack(context, 'Sepanduk aktiviti telah dimuat naik.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploadingBanner = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingBanner = false);
      showAppSnack(
        context,
        'Ralat tidak dijangka. Sila cuba lagi.',
        error: true,
      );
    }
  }

  String _apiDateTime(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${at.year.toString().padLeft(4, '0')}-${two(at.month)}-${two(at.day)} '
        '${two(at.hour)}:${two(at.minute)}:00';
  }

  Future<void> _save() async {
    final user = AppSession.instance.user;
    if (user == null) return;
    final errors = <String, String>{};

    if (_name.text.trim().length < 3) {
      errors['name'] = 'Masukkan nama $_nounLower.';
    }
    if (_lokalitiId <= 0) {
      errors['locality'] = 'Pilih pertubuhan.';
    }
    if ((int.tryParse(_type) ?? 0) <= 0) {
      errors['type'] = 'Pilih jenis $_nounLower.';
    }
    if (_startAt == null) {
      errors['date_start'] = 'Pilih tarikh & masa mula.';
    }
    if (_endAt == null) {
      errors['date_end'] = 'Pilih tarikh & masa tamat.';
    }
    final fees = double.tryParse(_fees.text.trim());
    if (fees == null || fees < 0) {
      errors['fees'] = 'Masukkan yuran yang sah.';
    }
    final startAt = _startAt == null ? '' : _apiDateTime(_startAt!);
    final endAt = _endAt == null ? '' : _apiDateTime(_endAt!);
    if (_startAt != null && _endAt != null && _endAt!.isBefore(_startAt!)) {
      errors['date_end'] = 'Tarikh & masa tamat mesti selepas mula.';
    }
    if (_startAt != null && _shouldEnforceCalmdown) {
      final minDay = _minStartDate;
      final startDay = DateTime(_startAt!.year, _startAt!.month, _startAt!.day);
      if (startDay.isBefore(minDay)) {
        final days = _selectedDayCalmdown ?? 0;
        errors['date_start'] = days > 0
            ? 'Tarikh mula mesti pada atau selepas ${_formatDay(minDay)} ($days hari selepas hari ini).'
            : 'Tarikh mula tidak boleh sebelum hari ini.';
      }
    }
    if (errors.isNotEmpty) {
      setState(() {
        _errors = errors;
        _banner = null;
      });
      return;
    }
    if (_isMesyuarat && _isNew && _templateAgendaLoading) {
      setState(() {
        _banner = 'Sila tunggu agenda selesai dimuatkan sebelum menyimpan.';
        _meetingTab = 'AGENDA MESYUARAT';
      });
      return;
    }
    String? agendaRepError;
    if (_isMesyuarat) {
      if (_isNew) {
        for (final agenda in _templateAgendas) {
          final qty = agenda.wajibPerwakilan ?? 0;
          if (qty <= 0) continue;
          final picked = _pendingAgendaPerwakilan[agenda.agenda]?.length ?? 0;
          if (picked != qty) {
            agendaRepError =
                'Pilih $qty perwakilan untuk agenda "${agenda.title}".';
            break;
          }
        }
      } else {
        for (final agenda in _agendas) {
          final qty = agenda.wajibPerwakilan ?? 0;
          if (qty <= 0) continue;
          if (agenda.perwakilan.length != qty) {
            agendaRepError =
                'Pilih $qty perwakilan untuk agenda "${agenda.title}".';
            break;
          }
        }
      }
    }
    if (agendaRepError != null) {
      setState(() {
        _banner = agendaRepError;
        _errors = const {};
        _meetingTab = 'AGENDA MESYUARAT';
      });
      return;
    }

    setState(() {
      _saving = true;
      _banner = null;
    });
    try {
      final saved = await Api.saveActivity(
        user: user.id,
        id: widget.activity?.id ?? 0,
        locality: _lokalitiId,
        type: _type,
        status: _status,
        name: _name.text.trim(),
        dateStart: startAt,
        dateEnd: endAt,
        venue: _venue.text.trim(),
        gmap: _gmap.text.trim(),
        fees: fees!,
        photo: _photo,
      );
      var pendingFailed = 0;
      if (_isNew) {
        if (_isMesyuarat) {
          for (final agenda in saved.agendas) {
            final qty = agenda.wajibPerwakilan ?? 0;
            if (qty <= 0) continue;
            final picks =
                _pendingAgendaPerwakilan[agenda.agenda] ??
                const <ActivityMeetingCandidateInfo>[];
            if (picks.length != qty) {
              pendingFailed++;
              continue;
            }
            try {
              await Api.saveActivityPerwakilan(
                user: user.id,
                agenda: agenda.id,
                people: [for (final person in picks) person.id],
              );
            } catch (_) {
              pendingFailed++;
            }
          }
        }
        for (final file in _pendingDocuments) {
          try {
            await Api.uploadActivityDocument(
              user: user.id,
              activity: saved.id,
              name: file.name,
              data: file.dataUrl,
            );
          } catch (_) {
            pendingFailed++;
          }
        }
      }
      if (!mounted) return;
      showAppSnack(
        context,
        pendingFailed > 0
            ? '$_noun baharu disimpan, tetapi $pendingFailed item perwakilan/dokumen gagal diproses.'
            : (_isNew
                  ? '$_noun baharu telah disimpan.'
                  : '$_noun telah dikemas kini.'),
        error: pendingFailed > 0,
      );
      _finish(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errors = error.errors;
        _banner = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _banner = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  Future<void> _recordAttendance() async {
    final user = AppSession.instance.user;
    final activity = widget.activity;
    if (user == null || activity == null) return;
    if (!await _ensureActiveMembers()) return;
    if (!mounted) return;
    final taken = {
      for (final attendee in _attendees)
        if (attendee.status == 'HADIR') attendee.user,
    };
    final available = [
      for (final member in _members!)
        if (!taken.contains(member.id)) member,
    ];
    if (available.isEmpty) {
      showAppSnack(
        context,
        'Semua ahli aktif telah direkod hadir untuk aktiviti ini.',
      );
      return;
    }
    final formKey = GlobalKey<_AttendanceFormState>();
    final count = await showAppDialog<int>(
      context,
      title: 'Rekod Kehadiran',
      subtitle: '${activity.refNo} · ${activity.name}',
      width: 520,
      barrierDismissible: false,
      child: _AttendanceForm(
        key: formKey,
        activityId: activity.id,
        members: available,
        initialAmount: activity.fees,
      ),
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Rekod Kehadiran',
          icon: Icons.how_to_reg_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
    );
    if (count == null || !mounted) return;
    setState(() => _hadir = count);
    showAppSnack(context, 'Kehadiran ahli telah direkodkan.');
    await _loadAttendees();
  }

  Future<void> _editAgenda(ActivityAgendaInfo agenda) async {
    final user = AppSession.instance.user;
    final activity = widget.activity;
    if (user == null || activity == null || !_canManage) return;
    if (!await _ensureActiveMembers()) return;
    if (!mounted) return;
    final formKey = GlobalKey<_AgendaFormState>();
    final updated = await showAppDialog<List<ActivityAgendaInfo>>(
      context,
      title: 'Agenda ${agenda.sort}',
      subtitle: agenda.title,
      width: 560,
      barrierDismissible: false,
      child: _AgendaForm(
        key: formKey,
        activityId: activity.id,
        agenda: agenda,
        members: _members ?? const [],
      ),
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Simpan Agenda',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
    );
    if (updated == null || !mounted) return;
    setState(() => _agendas = updated);
    showAppSnack(context, 'Agenda telah dikemas kini.');
  }

  List<ActivityPerwakilanInfo> _agendaSelectedReps(ActivityAgendaInfo agenda) {
    if (!_isNew) return agenda.perwakilan;
    final picks =
        _pendingAgendaPerwakilan[agenda.agenda] ??
        const <ActivityMeetingCandidateInfo>[];
    return [
      for (final person in picks)
        ActivityPerwakilanInfo(
          id: 0,
          lokaliti: _lokalitiId,
          lokalitiName: _selectedLokalitiShortName,
          people: person.id,
          name: person.name,
          mykad: person.mykad,
        ),
    ];
  }

  Future<void> _pickAgendaPerwakilan(ActivityAgendaInfo agenda) async {
    final user = AppSession.instance.user;
    if (user == null || !_canManage) return;
    final qty = agenda.wajibPerwakilan ?? 0;
    if (qty <= 0) return;
    if (_isNew) {
      if (_lokalitiId <= 0) {
        showAppSnack(context, 'Pilih pertubuhan terlebih dahulu.', error: true);
        return;
      }
    } else if (widget.activity == null) {
      return;
    }
    final initial = _isNew
        ? (_pendingAgendaPerwakilan[agenda.agenda] ??
              const <ActivityMeetingCandidateInfo>[])
        : [
            for (final rep in agenda.perwakilan)
              ActivityMeetingCandidateInfo(
                id: rep.people,
                name: rep.name,
                mykad: rep.mykad,
              ),
          ];
    final formKey = GlobalKey<_AgendaPerwakilanFormState>();
    final result = await showAppDialog<Object>(
      context,
      title: 'Perwakilan Agenda',
      subtitle: '${agenda.sort}. ${agenda.title}',
      width: 600,
      barrierDismissible: false,
      child: _AgendaPerwakilanForm(
        key: formKey,
        activityId: _isNew ? 0 : widget.activity!.id,
        localityId: _isNew ? _lokalitiId : 0,
        agendaId: agenda.id,
        isNew: _isNew,
        qty: qty,
        initial: initial,
      ),
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: _isNew ? 'Pilih Perwakilan' : 'Simpan Perwakilan',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
    );
    if (result == null || !mounted) return;
    if (result is List<ActivityMeetingCandidateInfo>) {
      setState(() {
        _pendingAgendaPerwakilan = {
          ..._pendingAgendaPerwakilan,
          agenda.agenda: result,
        };
        _banner = null;
      });
      showAppSnack(context, 'Pilihan perwakilan agenda dikemas kini.');
    } else if (result is List<ActivityAgendaInfo>) {
      setState(() => _agendas = result);
      showAppSnack(context, 'Perwakilan agenda telah disimpan.');
      await _loadAttendees();
    }
  }

  Future<void> _removeMeetingPerwakilan(
    ActivityMeetingPerwakilanInfo rep,
  ) async {
    final user = AppSession.instance.user;
    if (user == null || !_canManage) return;
    if (_isNew || rep.id <= 0) return;
    final confirmed = await showAppDialog<bool>(
      context,
      title: 'Buang perwakilan?',
      subtitle: rep.name,
      width: 420,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Buang',
          icon: Icons.person_remove_alt_1_rounded,
          color: AppColors.danger,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
      child: Text(
        'Ahli ini akan dibuang daripada senarai perwakilan mesyuarat ini.',
        style: T.body.copyWith(
          fontSize: 12.5,
          height: 1.7,
          color: AppColors.inkSoft,
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final updated = await Api.removeActivityMeetingPerwakilan(
        user: user.id,
        id: rep.id,
      );
      if (!mounted) return;
      setState(() => _meetingPerwakilan = updated);
      showAppSnack(context, 'Perwakilan telah dibuang.');
      await _loadAttendees();
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Ralat tidak dijangka. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Future<void> _uploadDocument() async {
    final user = AppSession.instance.user;
    final activity = widget.activity;
    if (user == null || !_canManage || _uploadingDoc) return;
    if (!_isNew && activity == null) return;
    final picked = await pickFileData(
      accept: '.pdf,.jpg,.jpeg,.png,.webp,.doc,.docx,.xls,.xlsx,.ppt,.pptx,.csv,.txt',
      maxBytes: 8 * 1024 * 1024,
    );
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz fail melebihi 8MB.', error: true);
      return;
    }
    final file = picked.file;
    if (file == null) return;
    if (_isNew) {
      setState(() => _pendingDocuments = [..._pendingDocuments, file]);
      showAppSnack(
        context,
        'Dokumen akan dimuat naik bersama $_nounLower baharu.',
      );
      return;
    }
    if (activity == null) return;
    setState(() => _uploadingDoc = true);
    try {
      final docs = await Api.uploadActivityDocument(
        user: user.id,
        activity: activity.id,
        name: file.name,
        data: file.dataUrl,
      );
      if (!mounted) return;
      setState(() {
        _documents = docs;
        _uploadingDoc = false;
      });
      showAppSnack(context, 'Dokumen telah dimuat naik.');
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _uploadingDoc = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploadingDoc = false);
      showAppSnack(
        context,
        'Ralat tidak dijangka. Sila cuba lagi.',
        error: true,
      );
    }
  }

  Future<void> _deleteDocument(ActivityDocumentInfo doc) async {
    final user = AppSession.instance.user;
    if (user == null || !_canManage) return;
    final confirmed = await showAppDialog<bool>(
      context,
      title: 'Padam lampiran?',
      subtitle: doc.name,
      width: 420,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Padam',
          icon: Icons.delete_outline_rounded,
          color: AppColors.danger,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
      child: Text(
        'Fail ini akan dipadam dan tidak boleh dilihat lagi oleh perwakilan.',
        style: T.body.copyWith(
          fontSize: 12.5,
          height: 1.7,
          color: AppColors.inkSoft,
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final docs = await Api.deleteActivityDocument(user: user.id, id: doc.id);
      if (!mounted) return;
      setState(() => _documents = docs);
      showAppSnack(context, 'Lampiran telah dipadam.');
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Ralat tidak dijangka. Sila cuba lagi.',
        error: true,
      );
    }
  }

  void _removePendingDocument(int index) {
    if (index < 0 || index >= _pendingDocuments.length) return;
    setState(() {
      _pendingDocuments = [..._pendingDocuments]..removeAt(index);
    });
    showAppSnack(context, 'Lampiran telah dibuang.');
  }

  Future<void> _editAttendeeStatus(ActivityAttendee attendee) async {
    final user = AppSession.instance.user;
    final activity = widget.activity;
    if (user == null || activity == null || !_canManage || attendee.id <= 0) {
      return;
    }
    final formKey = GlobalKey<_AttendanceStatusFormState>();
    final hadir = await showAppDialog<int>(
      context,
      title: 'Status Kehadiran',
      subtitle: attendee.name,
      width: 520,
      barrierDismissible: false,
      child: _AttendanceStatusForm(
        key: formKey,
        activityId: activity.id,
        attendee: attendee,
      ),
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Simpan Status',
          icon: Icons.check_rounded,
          onTap: () => formKey.currentState?.submit(),
        ),
      ],
    );
    if (hadir == null || !mounted) return;
    setState(() => _hadir = hadir);
    showAppSnack(context, 'Status kehadiran telah dikemas kini.');
    await _loadAttendees();
  }

  Widget _pdfButton() {
    return Tooltip(
      message: 'Muat turun laporan PDF',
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

  Widget _meetingQrTab() {
    final activity = widget.activity;
    if (_isNew || activity == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'Kod QR dan pautan awam tersedia selepas $_nounLower disimpan.',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
      );
    }
    final url = activityPublicUrl(activity.refNo);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Imbas kod QR untuk membuka halaman awam $_nounLower ini.',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
        const SizedBox(height: 16),
        Center(child: QrView(data: url, size: 176)),
        const SizedBox(height: 12),
        Center(
          child: Text(
            activity.refNo,
            style: T.label.copyWith(
              fontSize: 12,
              color: AppColors.ink,
              letterSpacing: 0.6,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Center(
          child: InkWell(
            onTap: () => openExternal(url),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                url,
                textAlign: TextAlign.center,
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.info,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Kongsi ke WhatsApp',
          icon: Icons.share_rounded,
          color: const Color(0xFF25D366),
          expand: true,
          onTap: () => _shareWhatsApp(activity, url),
        ),
      ],
    );
  }

  Widget _meetingAttendanceTab() {
    if (_isNew) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'Kehadiran boleh direkodkan selepas $_nounLower disimpan.',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
      );
    }
    final summary = Row(
      children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.groups_2_outlined,
            size: 20,
            color: AppColors.brandDeep,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_hadir ahli telah direkod hadir',
                style: T.h3.copyWith(fontSize: 13.5),
              ),
              const SizedBox(height: 2),
              Text(
                _canManage
                    ? 'Rekod kehadiran ahli melalui butang Rekod Kehadiran.'
                    : 'Paparan baca sahaja. Kehadiran direkodkan oleh pasukan pengurusan.',
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.faint,
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final record = _canManage
        ? PrimaryButton(
            label: 'Rekod Kehadiran',
            icon: Icons.how_to_reg_rounded,
            small: true,
            onTap: _recordAttendance,
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (record == null) return summary;
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: 10),
                  Align(alignment: Alignment.centerRight, child: record),
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: summary),
                const SizedBox(width: 12),
                record,
              ],
            );
          },
        ),
        if (_attendees.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.line),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 620;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide) ...[
                    const SizedBox(height: 4),
                    _attendeeHeaderRow(),
                  ],
                  const SizedBox(height: 4),
                  for (final attendee in _attendees)
                    _attendeeRow(attendee, wide: wide),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _meetingCard() {
    final tabs = <(String, String, IconData, int)>[
      (
        'PERWAKILAN',
        'PERWAKILAN',
        Icons.groups_2_outlined,
        _visiblePerwakilan.length,
      ),
      (
        'AGENDA MESYUARAT',
        'AGENDA MESYUARAT',
        Icons.list_alt_rounded,
        _isNew ? _templateAgendas.length : _agendas.length,
      ),
      (
        'LAMPIRAN DOKUMEN',
        'LAMPIRAN DOKUMEN',
        Icons.attach_file_rounded,
        _documentsCount,
      ),
      ('QR & SIARAYA', 'QR & SIARAYA', Icons.qr_code_rounded, -1),
      (
        'KEHADIRAN MESYUARAT',
        'KEHADIRAN MESYUARAT',
        Icons.how_to_reg_rounded,
        _isNew ? 0 : _hadir,
      ),
    ];
    return SectionCard(
      title: 'Pengurusan $_noun',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < tabs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  _meetingTabButton(
                    tabs[i].$1,
                    tabs[i].$2,
                    tabs[i].$3,
                    tabs[i].$4,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_meetingTab == 'AGENDA MESYUARAT')
            _meetingAgendaTab()
          else if (_meetingTab == 'LAMPIRAN DOKUMEN')
            _meetingDocumentsTab()
          else if (_meetingTab == 'QR & SIARAYA')
            _meetingQrTab()
          else if (_meetingTab == 'KEHADIRAN MESYUARAT')
            _meetingAttendanceTab()
          else
            _meetingPerwakilanTab(),
        ],
      ),
    );
  }

  Widget _meetingTabButton(String key, String label, IconData icon, int count) {
    final active = _meetingTab == key;
    final showCount = count >= 0;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() => _meetingTab = key);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.brand : AppColors.bg,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? AppColors.brand : AppColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: active ? Colors.white : AppColors.inkSoft,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: T.label.copyWith(
                fontSize: 11,
                color: active ? Colors.white : AppColors.inkSoft,
              ),
            ),
            if (showCount) ...[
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
          ],
        ),
      ),
    );
  }

  Widget _meetingPerwakilanTab() {
    final visible = _visiblePerwakilan;
    final note = _canManage
        ? 'Pimpinan pertubuhan dipaparkan secara automatik. Perwakilan ahli dipilih melalui tab Agenda Mesyuarat.'
        : 'Senarai perwakilan mesyuarat ini.';
    final loadingPimpinan =
        _lokalitiId > 0 &&
        _pimpinanLokaliti == null &&
        !_pimpinanFailed &&
        visible.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          note,
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
        const SizedBox(height: 10),
        if (_lokalitiId <= 0)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Pilih pertubuhan terlebih dahulu untuk memaparkan perwakilan.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          )
        else if (loadingPimpinan)
          const Padding(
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
          )
        else if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              _isNew
                  ? 'Tiada pimpinan atau ahli dipilih untuk $_nounLower ini.'
                  : 'Tiada perwakilan direkodkan untuk $_nounLower ini.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          )
        else
          _meetingPerwakilanTable(visible),
      ],
    );
  }

  Widget _meetingPerwakilanTable(List<ActivityMeetingPerwakilanInfo> visible) {
    return SimpleTable(
      minWidth: 860,
      rowPadding: const EdgeInsets.symmetric(vertical: 10),
      columns: const [
        TableCol('No', flex: 1, align: TextAlign.center),
        TableCol('Nama', flex: 4),
        TableCol('Pertubuhan', flex: 4),
        TableCol('Tel', flex: 2),
        TableCol('E-mel', flex: 4),
        TableCol('Jawatan', flex: 2),
        TableCol('', flex: 1, align: TextAlign.center),
      ],
      rows: [
        for (var i = 0; i < visible.length; i++)
          _meetingPerwakilanCells(visible[i], i + 1),
      ],
    );
  }

  List<Widget> _meetingPerwakilanCells(
    ActivityMeetingPerwakilanInfo rep,
    int no,
  ) {
    final org = rep.lokalitiName.isNotEmpty
        ? rep.lokalitiName
        : (rep.lokalitiNameFull.isNotEmpty ? rep.lokalitiNameFull : '—');
    final roleLabel = rep.roleName.isNotEmpty
        ? rep.roleName
        : (rep.isPimpinan ? 'PIMPINAN' : 'AHLI');
    return [
      Text(
        '$no',
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
      ),
      Row(
        children: [
          MemberAvatar(name: rep.name, size: 32, photoUrl: rep.photoUrl),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              rep.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
            ),
          ),
        ],
      ),
      Text(
        org,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.inkSoft),
      ),
      Text(
        rep.tel.isEmpty ? '—' : rep.tel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
      ),
      Text(
        rep.email.isEmpty ? '—' : rep.email,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
      ),
      StatusChip(
        label: roleLabel,
        tone: rep.isPimpinan ? StatusTone.violet : StatusTone.neutral,
        showDot: false,
      ),
      if (_canManage && !_isNew && rep.id > 0)
        InkWell(
          onTap: () => _removeMeetingPerwakilan(rep),
          borderRadius: BorderRadius.circular(8),
          child: Tooltip(
            message: 'Buang perwakilan',
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.delete_outline_rounded,
                size: 17,
                color: AppColors.danger,
              ),
            ),
          ),
        )
      else
        const SizedBox(height: 29),
    ];
  }

  Widget _meetingAgendaTab() {
    if (_isNew) {
      final ready = (int.tryParse(_type) ?? 0) > 0 && _lokalitiId > 0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Agenda dimuatkan mengikut peringkat pertubuhan yang dipilih.',
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
          ),
          const SizedBox(height: 10),
          if (!ready)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Pilih jenis dan pertubuhan untuk memaparkan agenda mesyuarat.',
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.faint,
                ),
              ),
            )
          else if (_templateAgendaLoading)
            const Padding(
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
            )
          else if (_templateAgendas.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Tiada agenda untuk jenis dan peringkat pertubuhan ini.',
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.faint,
                ),
              ),
            )
          else
            for (var i = 0; i < _templateAgendas.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _agendaRow(_templateAgendas[i]),
            ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Agenda dijana berdasarkan jenis dan peringkat pertubuhan $_nounLower ini.',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
        const SizedBox(height: 10),
        if (_agendas.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Tiada agenda direkodkan untuk $_nounLower ini.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          )
        else
          for (var i = 0; i < _agendas.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _agendaRow(_agendas[i]),
          ],
      ],
    );
  }

  Widget _agendaRow(ActivityAgendaInfo agenda) {
    final csMissing =
        agenda.wajibCadangSokong &&
        (agenda.pencadang <= 0 || agenda.penyokong <= 0);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.brandSoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${agenda.sort}',
                  style: T.label.copyWith(
                    fontSize: 11,
                    color: AppColors.brandDeep,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  agenda.title,
                  style: T.label.copyWith(
                    fontSize: 12.5,
                    color: AppColors.ink,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 36, top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (agenda.wajibCadangSokong)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      StatusChip(
                        label: 'Wajib pencadang & penyokong',
                        tone: csMissing
                            ? StatusTone.warning
                            : StatusTone.success,
                        showDot: false,
                      ),
                    ],
                  ),
                if (agenda.result.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Text(
                      agenda.result.trim(),
                      style: T.bodySm.copyWith(
                        fontSize: 12,
                        color: AppColors.inkSoft,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                if (agenda.wajibCadangSokong ||
                    agenda.pencadang > 0 ||
                    agenda.penyokong > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Pencadang: ${agenda.pencadangName.isEmpty ? '—' : agenda.pencadangName}'
                    '  ·  Penyokong: ${agenda.penyokongName.isEmpty ? '—' : agenda.penyokongName}',
                    style: T.bodySm.copyWith(
                      fontSize: 11,
                      color: AppColors.muted,
                    ),
                  ),
                ],
                if ((agenda.wajibPerwakilan ?? 0) > 0) ...[
                  const SizedBox(height: 10),
                  _agendaPerwakilanBlock(agenda),
                ],
                if (_canManage && agenda.id > 0) ...[
                  const SizedBox(height: 10),
                  GhostButton(
                    label: 'Sunting Agenda',
                    icon: Icons.edit_outlined,
                    small: true,
                    onTap: () => _editAgenda(agenda),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _agendaPerwakilanBlock(ActivityAgendaInfo agenda) {
    final qty = agenda.wajibPerwakilan ?? 0;
    if (qty <= 0) return const SizedBox.shrink();
    final selected = _agendaSelectedReps(agenda);
    final complete = selected.length == qty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusChip(
                label: 'Wajib $qty perwakilan',
                tone: complete ? StatusTone.success : StatusTone.warning,
                showDot: false,
              ),
              StatusChip(
                label: '${selected.length}/$qty dipilih',
                tone: complete ? StatusTone.success : StatusTone.warning,
                showDot: false,
              ),
            ],
          ),
          if (selected.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _canManage
                    ? 'Sila pilih $qty ahli sebagai perwakilan (wajib).'
                    : 'Tiada perwakilan dipilih.',
                style: T.bodySm.copyWith(fontSize: 11, color: AppColors.muted),
              ),
            )
          else
            for (final rep in selected)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Row(
                  children: [
                    MemberAvatar(name: rep.name, size: 30),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rep.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.label.copyWith(
                              fontSize: 12,
                              color: AppColors.ink,
                            ),
                          ),
                          if (rep.mykad.trim().isNotEmpty)
                            Text(
                              rep.mykad.trim(),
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
          if (_canManage) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: GhostButton(
                label: selected.isEmpty
                    ? 'Pilih Perwakilan'
                    : 'Ubah Perwakilan',
                icon: Icons.groups_2_outlined,
                small: true,
                onTap: () => _pickAgendaPerwakilan(agenda),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _meetingDocumentsTab() {
    final note = _canManage
        ? (_isNew
              ? 'Dokumen akan dimuat naik selepas $_nounLower disimpan. Perwakilan boleh melihat atau memuat turunnya.'
              : 'Muat naik dokumen untuk perwakilan lihat atau muat turun.')
        : 'Dokumen mesyuarat untuk rujukan perwakilan.';
    final upload = _canManage && (_isNew || _documentsEnabled)
        ? PrimaryButton(
            label: 'Muat Naik Dokumen',
            icon: Icons.upload_file_rounded,
            small: true,
            busy: _uploadingDoc,
            onTap: _uploadingDoc ? null : _uploadDocument,
          )
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final text = Text(
              note,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            );
            if (upload == null) return text;
            if (constraints.maxWidth < 560) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [text, const SizedBox(height: 10), upload],
              );
            }
            return Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: 12),
                upload,
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        if (_isNew ? _pendingDocuments.isEmpty : _documents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text(
              'Tiada lampiran dokumen dimuat naik.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          )
        else if (_isNew)
          for (var i = 0; i < _pendingDocuments.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _pendingDocumentRow(_pendingDocuments[i], i),
          ]
        else
          for (var i = 0; i < _documents.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _meetingDocumentRow(_documents[i]),
          ],
      ],
    );
  }

  String _fileSizeLabel(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  (IconData, Color, Color) _documentVisual(String name) {
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (ext == 'pdf') {
      return (
        Icons.picture_as_pdf_rounded,
        AppColors.danger,
        AppColors.dangerSoft,
      );
    }
    if (const ['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
      return (Icons.image_outlined, AppColors.info, AppColors.infoSoft);
    }
    if (const ['xls', 'xlsx', 'csv'].contains(ext)) {
      return (
        Icons.table_chart_rounded,
        AppColors.success,
        AppColors.successSoft,
      );
    }
    if (const ['doc', 'docx'].contains(ext)) {
      return (Icons.description_outlined, AppColors.info, AppColors.infoSoft);
    }
    if (const ['ppt', 'pptx'].contains(ext)) {
      return (
        Icons.slideshow_outlined,
        AppColors.brandDeep,
        AppColors.brandSoft,
      );
    }
    return (Icons.insert_drive_file_rounded, AppColors.muted, AppColors.bg);
  }

  Widget _pendingDocumentRow(PickedFileData file, int index) {
    final (icon, color, bg) = _documentVisual(file.name);
    final meta = [
      _fileSizeLabel(file.size),
      'Belum dimuat naik',
    ].where((item) => item.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(
                    fontSize: 12,
                    color: AppColors.ink,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  meta,
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          if (_canManage)
            _documentAction(
              Icons.delete_outline_rounded,
              'Buang',
              AppColors.danger,
              () => _removePendingDocument(index),
            ),
        ],
      ),
    );
  }

  Widget _meetingDocumentRow(ActivityDocumentInfo doc) {
    final name = doc.name;
    final (icon, color, bg) = _documentVisual(name);
    final meta = [
      doc.sizeLabel,
      doc.date,
    ].where((item) => item.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(
                    fontSize: 12,
                    color: AppColors.ink,
                    height: 1.35,
                  ),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    meta,
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.faint,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _documentAction(
                Icons.visibility_outlined,
                'Lihat dokumen',
                AppColors.inkSoft,
                () => openExternal(doc.viewUrl),
              ),
              _documentAction(
                Icons.download_rounded,
                'Muat turun',
                AppColors.brandDeep,
                () => openExternal(doc.downloadUrl),
              ),
              if (_canManage)
                _documentAction(
                  Icons.delete_outline_rounded,
                  'Padam',
                  AppColors.danger,
                  () => _deleteDocument(doc),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _documentAction(
    IconData icon,
    String tooltip,
    Color color,
    VoidCallback onTap,
  ) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }

  StatusTone _attendeeTone(String status) {
    switch (status) {
      case 'HADIR':
        return StatusTone.success;
      case 'TIDAK HADIR':
        return StatusTone.danger;
      case 'MAYBE':
        return StatusTone.warning;
      default:
        return StatusTone.neutral;
    }
  }

  Widget _attendeeStatusChip(ActivityAttendee attendee) {
    final chip = StatusChip(
      label: attendee.statusLabel,
      tone: _attendeeTone(attendee.status),
      showDot: false,
    );
    if (!_canManage || attendee.id <= 0) return chip;
    return InkWell(
      onTap: () => _editAttendeeStatus(attendee),
      borderRadius: BorderRadius.circular(20),
      child: Tooltip(message: 'Kemas kini status kehadiran', child: chip),
    );
  }

  Widget _pimpinanLokalitiCard() {
    final people = _pimpinanLokaliti;
    Widget body;
    if (_lokalitiId <= 0) {
      body = Text(
        'Pilih pertubuhan untuk memaparkan pimpinan pertubuhan.',
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
      );
    } else if (people == null && !_pimpinanFailed) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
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
    } else if (_pimpinanFailed) {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const InfoBanner(
            text: 'Gagal memuatkan senarai pimpinan pertubuhan.',
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(
              label: 'Cuba Semula',
              icon: Icons.refresh_rounded,
              small: true,
              onTap: _loadPimpinanLokaliti,
            ),
          ),
        ],
      );
    } else if (people == null || people.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Tiada pimpinan direkodkan untuk pertubuhan ini.',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < people.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            _pimpinanLokalitiRow(people[i]),
          ],
        ],
      );
    }
    return SectionCard(
      title: 'Pimpinan Pertubuhan',
      trailing: people == null
          ? null
          : StatusChip(
              label: '${people.length} pimpinan',
              tone: StatusTone.violet,
              showDot: false,
            ),
      child: body,
    );
  }

  Widget _pimpinanLokalitiRow(LokalitiPerson person) {
    final active = person.status == 'ACTIVE';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name.isEmpty ? 'Ahli' : person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (person.email.isNotEmpty) person.email,
                    if (person.dateStart.isNotEmpty)
                      'Sejak ${person.dateLabel}',
                  ].join(' · '),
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
          Wrap(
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
          ),
        ],
      ),
    );
  }

  void _shareWhatsApp(ActivityInfo activity, String url) {
    final lines = <String>[
      '*JEMPUTAN ${_noun.toUpperCase()}*',
      '',
      '*${activity.name}*',
      'Rujukan: ${activity.refNo}',
      'Tarikh: ${activity.fullScheduleLabel}',
      if (activity.venue.trim().isNotEmpty) 'Tempat: ${activity.venue.trim()}',
      if (activity.lokalitiShortName.trim().isNotEmpty)
        'Pertubuhan: ${activity.lokalitiShortName.trim()}',
      'Yuran: ${activity.fees <= 0 ? 'Percuma' : activity.feesLabel}',
      '',
      'Imbas kod QR atau buka pautan berikut untuk maklumat penuh:',
      url,
    ];
    openExternal(
      'https://wa.me/?text=${Uri.encodeComponent(lines.join('\n'))}',
    );
  }

  Future<void> _downloadPdf() async {
    final activity = widget.activity;
    final user = AppSession.instance.user;
    if (activity == null || _downloadingPdf) return;
    setState(() => _downloadingPdf = true);
    try {
      if (_attendees.isEmpty && _hadir > 0) {
        try {
          final fresh = await Api.activity(activity.id, user: user?.id);
          if (mounted) {
            setState(() {
              _hadir = fresh.hadir;
              _attendees = fresh.attendees;
            });
          }
        } catch (_) {
          // Report still prints the summary without the attendance rows.
        }
      }
      final project = AppSession.instance.project ?? await Api.project();
      final bytes = await buildActivityReportPdf(
        project: project,
        activity: activity,
        attendees: _attendees,
      );
      final slug = activity.refNo.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-');
      await downloadBytes(bytes, 'laporan-$slug.pdf', type: 'application/pdf');
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Laporan PDF gagal dijana. Sila cuba lagi.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _downloadingPdf = false);
    }
  }

  Future<void> _delete() async {
    final user = AppSession.instance.user;
    final activity = widget.activity;
    if (user == null || activity == null) return;
    if (_hadir > 0) {
      setState(
        () => _banner =
            '$_noun tidak boleh dipadam kerana mempunyai rekod kehadiran.',
      );
      return;
    }
    final confirmed = await showAppDialog<bool>(
      context,
      title: 'Padam $_nounLower?',
      subtitle: activity.name,
      width: 460,
      actions: [
        GhostButton(
          label: 'Batal',
          onTap: () => Navigator.of(context).pop(false),
        ),
        PrimaryButton(
          label: 'Padam',
          icon: Icons.delete_outline_rounded,
          color: AppColors.danger,
          onTap: () => Navigator.of(context).pop(true),
        ),
      ],
      child: Text(
        '$_noun ini akan dipadam daripada senarai dan portal ahli.',
        style: T.body.copyWith(
          fontSize: 12.5,
          height: 1.7,
          color: AppColors.inkSoft,
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await Api.deleteActivity(id: activity.id, user: user.id);
      if (!mounted) return;
      showAppSnack(context, '$_noun telah dipadam.', error: true);
      _finish(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _banner = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _banner = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = _content(context);
    if (widget.embedded) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1340),
          child: content,
        ),
      );
    }
    final mobile = Breakpoints.mobile(context);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          _topBar(context),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                mobile ? 16 : 30,
                24,
                mobile ? 16 : 30,
                40,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1340),
                  child: content,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: _readOnly ? '$_noun · Paparan' : '$_noun · Pengurusan',
          title: _isNew ? '$_noun Baharu' : widget.activity!.refNo,
          subtitle: _isNew
              ? 'Isi maklumat $_nounLower. Nombor rujukan dijana secara automatik.'
              : widget.activity!.name,
          badge: ActivityStatusChip(status: _status),
          actions: [
            if (widget.embedded)
              GhostButton(
                label: 'Kembali',
                icon: Icons.arrow_back_rounded,
                onTap: _saving || _deleting ? null : () => _finish(false),
              ),
            if (!_isNew && _canManage)
              GhostButton(
                label: 'Padam',
                icon: Icons.delete_outline_rounded,
                danger: true,
                onTap: _saving || _deleting ? null : _delete,
              ),
            if (_isNew || _canManage)
              PrimaryButton(
                label: 'Simpan',
                icon: Icons.check_rounded,
                busy: _saving,
                onTap: _saving || _deleting ? null : _save,
              ),
            if (!_isNew) _pdfButton(),
          ],
        ),
        const SizedBox(height: 20),
        if (_banner != null) ...[
          InfoBanner(
            text: _banner!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 16),
        ],
        _bannerBlock(context),
        const SizedBox(height: 16),
        SectionCard(
          title: _isNew || _readOnly
              ? 'Maklumat $_noun'
              : 'Sunting Maklumat $_noun',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final jenis = SearchPickerField(
                    label: _isMesyuarat ? 'Jenis mesyuarat' : 'Jenis aktiviti',
                    hint: 'Pilih jenis',
                    searchHint: 'Cari jenis...',
                    value: _type,
                    enabled: !_readOnly,
                    errorText: _errors['type'],
                    options: _typeOptions,
                    onChanged: (value) {
                      final nextType = value ?? _type;
                      var clearedLokaliti = false;
                      setState(() {
                        if (nextType != _type) {
                          _pendingAgendaPerwakilan = const {};
                        }
                        _type = nextType;
                        final required = _lokalitiTypeFor(nextType);
                        final current = _lokalitiById(_lokalitiId);
                        if (required != null &&
                            current != null &&
                            current.typeName.toUpperCase() != required) {
                          _lokalitiId = 0;
                          _pendingAgendaPerwakilan = const {};
                          clearedLokaliti = true;
                        }
                        _errors = Map.of(_errors)..remove('type');
                      });
                      if (clearedLokaliti) _loadPimpinanLokaliti();
                      _loadTemplateAgendas();
                    },
                  );
                  final lokaliti = SearchPickerField(
                    label: 'Pertubuhan',
                    hint: 'Pilih pertubuhan',
                    searchHint: 'Cari pertubuhan...',
                    value: _lokalitiId > 0 ? '$_lokalitiId' : null,
                    enabled: !_readOnly,
                    errorText: _errors['locality'],
                    options: _lokalitiOptions,
                    onChanged: (value) {
                      final nextId = int.tryParse(value ?? '') ?? 0;
                      setState(() {
                        final changed = nextId != _lokalitiId;
                        _lokalitiId = nextId;
                        if (_isNew && changed) {
                          _pendingAgendaPerwakilan = const {};
                        }
                        _errors = Map.of(_errors)..remove('locality');
                      });
                      _loadPimpinanLokaliti();
                      _loadTemplateAgendas();
                    },
                  );
                  if (constraints.maxWidth < 640) {
                    return Column(
                      children: [jenis, const SizedBox(height: 15), lokaliti],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 4, child: jenis),
                      const SizedBox(width: 12),
                      Expanded(flex: 8, child: lokaliti),
                    ],
                  );
                },
              ),
              const SizedBox(height: 15),
              AppTextField(
                label: 'Nama $_nounLower',
                hint: _isMesyuarat
                    ? 'Contoh: Mesyuarat AJK Bil. 10/2026'
                    : 'Contoh: Program Khidmat Komuniti',
                controller: _name,
                enabled: !_readOnly,
                errorText: _errors['name'],
              ),
              const SizedBox(height: 15),
              LayoutBuilder(
                builder: (context, constraints) {
                  final start = DateTimePickerField(
                    label: 'Tarikh & masa mula',
                    value: _startAt,
                    enabled: !_readOnly,
                    errorText: _errors['date_start'],
                    minDate: _minStartDate,
                    onChanged: (value) => setState(() {
                      _startAt = value;
                      if (_endAt != null &&
                          value != null &&
                          _endAt!.isBefore(value)) {
                        _endAt = null;
                      }
                      _errors = Map.of(_errors)
                        ..remove('date_start')
                        ..remove('date_end');
                    }),
                  );
                  final end = DateTimePickerField(
                    label: 'Tarikh & masa tamat',
                    value: _endAt,
                    enabled: !_readOnly,
                    errorText: _errors['date_end'],
                    minDateTime: _startAt,
                    onChanged: (value) => setState(() {
                      _endAt =
                          value != null &&
                              _startAt != null &&
                              value.isBefore(_startAt!)
                          ? _startAt
                          : value;
                      _errors = Map.of(_errors)..remove('date_end');
                    }),
                  );
                  final fees = AppTextField(
                    label: 'Yuran (RM)',
                    hint: '0.00',
                    controller: _fees,
                    keyboardType: TextInputType.number,
                    enabled: !_readOnly,
                    errorText: _errors['fees'],
                  );
                  if (constraints.maxWidth < 640) {
                    return Column(
                      children: [
                        start,
                        const SizedBox(height: 15),
                        end,
                        const SizedBox(height: 15),
                        fees,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: start),
                      const SizedBox(width: 12),
                      Expanded(flex: 3, child: end),
                      const SizedBox(width: 12),
                      Expanded(flex: 2, child: fees),
                    ],
                  );
                },
              ),
              const SizedBox(height: 15),
              LayoutBuilder(
                builder: (context, constraints) {
                  final venue = AppTextField(
                    label: 'Tempat',
                    hint: 'Dewan / bangunan / lokasi',
                    controller: _venue,
                    enabled: !_readOnly,
                    errorText: _errors['venue'],
                  );
                  final gmap = AppTextField(
                    label: 'Pautan Google Maps',
                    hint: 'https://maps.app.goo.gl/...',
                    controller: _gmap,
                    enabled: !_readOnly,
                    errorText: _errors['gmap'],
                  );
                  if (constraints.maxWidth < 640) {
                    return Column(
                      children: [venue, const SizedBox(height: 15), gmap],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: venue),
                      const SizedBox(width: 12),
                      Expanded(child: gmap),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        if (_isMesyuarat) ...[const SizedBox(height: 16), _meetingCard()],
        if (!_isMesyuarat) ...[
          const SizedBox(height: 16),
          _pimpinanLokalitiCard(),
        ],
      ],
    );
  }

  String _attendeeDate(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return formatApiDate(raw);
    String two(int value) => value.toString().padLeft(2, '0');
    return '${formatApiDate(raw)} · ${two(parsed.hour)}:${two(parsed.minute)}';
  }

  Widget _attendeeHeaderRow() {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 6),
      child: Row(
        children: [
          const SizedBox(width: 44),
          Expanded(
            child: Text(
              'Ahli',
              style: T.micro.copyWith(fontSize: 8.5, color: AppColors.faint),
            ),
          ),
          SizedBox(
            width: 170,
            child: Text(
              'Tarikh Hadir',
              style: T.micro.copyWith(fontSize: 8.5, color: AppColors.faint),
            ),
          ),
          SizedBox(
            width: 162,
            child: Text(
              'Kaedah',
              style: T.micro.copyWith(fontSize: 8.5, color: AppColors.faint),
            ),
          ),
          SizedBox(
            width: 90,
            child: Text(
              'Yuran (RM)',
              textAlign: TextAlign.right,
              style: T.micro.copyWith(fontSize: 8.5, color: AppColors.faint),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendeeRow(ActivityAttendee attendee, {required bool wide}) {
    final amount = Text(
      'RM ${attendee.fees.toStringAsFixed(2)}',
      textAlign: wide ? TextAlign.right : TextAlign.left,
      style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          MemberAvatar(
            name: attendee.name,
            size: 34,
            photoUrl: facePhotoUrl(attendee.user, attendee.faceRegisteredAt),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attendee.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: _attendeeStatusChip(attendee),
                ),
                if (!wide) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Hadir ${_attendeeDate(attendee.date)}',
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.faint,
                    ),
                  ),
                  if (attendee.excuse.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'Alasan: ${attendee.excuse.trim()}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T.bodySm.copyWith(
                        fontSize: 10.5,
                        color: AppColors.muted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _payBadge(attendee),
                  ),
                ] else if (attendee.excuse.trim().isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Alasan: ${attendee.excuse.trim()}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 12),
            SizedBox(
              width: 158,
              child: Text(
                _attendeeDate(attendee.date),
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.muted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(width: 150, child: _payBadge(attendee)),
            SizedBox(width: 90, child: amount),
          ] else ...[
            const SizedBox(width: 10),
            amount,
          ],
        ],
      ),
    );
  }

  Widget _payBadge(ActivityAttendee attendee) {
    final ref = attendee.payRef.trim();
    final label = ref.isEmpty
        ? attendee.payMethodLabel
        : '${attendee.payMethodLabel} · $ref';
    return StatusChip(
      label: label,
      tone: _payTone(attendee.payMethod),
      showDot: false,
    );
  }

  StatusTone _payTone(String method) {
    switch (method) {
      case 'CASH':
        return StatusTone.success;
      case 'FPX':
        return StatusTone.info;
      case 'TRANSFER':
        return StatusTone.violet;
      default:
        return StatusTone.neutral;
    }
  }

  void _finish(bool saved) {
    final done = widget.onDone;
    if (done != null) {
      done(saved);
      return;
    }
    if (saved) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Widget _bannerBlock(BuildContext context) {
    final photo = _photo;
    final fallback = Image.asset(
      'assets/images/aktiviti_default_banner.jpg',
      fit: BoxFit.cover,
    );
    final image = photo.isEmpty
        ? fallback
        : Image.network(
            '$kApiBase/upload/activity/$photo',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: SizedBox(
        height: Breakpoints.mobile(context) ? 150 : 200,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            image,
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0x73000000)],
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x59000000),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'SEPANDUK ${_noun.toUpperCase()}',
                  style: T.micro.copyWith(
                    fontSize: 8.5,
                    color: Colors.white,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ),
            if (_canManage)
              Positioned(
                right: 14,
                bottom: 12,
                child: PrimaryButton(
                  label: photo.isEmpty
                      ? 'Muat naik sepanduk'
                      : 'Ganti sepanduk',
                  icon: Icons.upload_rounded,
                  small: true,
                  busy: _uploadingBanner,
                  onTap: _saving || _deleting ? null : _uploadBanner,
                ),
              ),
          ],
        ),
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
            _readOnly
                ? 'BUTIRAN ${_noun.toUpperCase()}'
                : (_isNew
                      ? '${_noun.toUpperCase()} BAHARU'
                      : 'SUNTING ${_noun.toUpperCase()}'),
            style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

class _AttendanceForm extends StatefulWidget {
  const _AttendanceForm({
    super.key,
    required this.activityId,
    required this.members,
    required this.initialAmount,
  });

  final int activityId;
  final List<LiveUser> members;
  final double initialAmount;

  @override
  State<_AttendanceForm> createState() => _AttendanceFormState();
}

class _AttendanceFormState extends State<_AttendanceForm> {
  final _amount = TextEditingController();
  String? _memberId;
  String? _method;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _amount.text = widget.initialAmount.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (_busy) return;
    final user = AppSession.instance.user;
    if (user == null) return;
    final amount = double.tryParse(_amount.text.trim());
    final errors = <String, String>{};
    if (_memberId == null) errors['member'] = 'Pilih ahli.';
    if (_method == null) errors['method'] = 'Pilih kaedah bayaran.';
    if (amount == null || amount < 0) {
      errors['amount'] = 'Masukkan jumlah yang sah.';
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final hadir = await Api.recordAttendance(
        user: user.id,
        activity: widget.activityId,
        people: int.parse(_memberId!),
        method: _method!,
        amount: amount!,
      );
      if (!mounted) return;
      Navigator.of(context).pop(hadir);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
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
        SearchPickerField(
          label: 'Ahli',
          hint: 'Pilih ahli',
          searchHint: 'Cari nama / MyKad...',
          value: _memberId,
          errorText: _errors['member'],
          options: [
            for (final member in widget.members)
              PickerOption(
                value: '${member.id}',
                label: member.name,
                detail: member.mykad.isEmpty ? member.email : member.mykad,
              ),
          ],
          onChanged: (value) => setState(() {
            _memberId = value;
            _errors = Map.of(_errors)..remove('member');
          }),
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: 'Kaedah bayaran',
          hint: 'Pilih kaedah',
          searchHint: 'Cari kaedah...',
          value: _method,
          errorText: _errors['method'],
          options: [
            for (final method in kActivityPayMethods)
              PickerOption(
                value: method,
                label: activityPayMethodLabel(method),
              ),
          ],
          onChanged: (value) => setState(() {
            _method = value;
            _errors = Map.of(_errors)..remove('method');
          }),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Jumlah dibayar (RM)',
          hint: '0.00',
          controller: _amount,
          keyboardType: TextInputType.number,
          errorText: _errors['amount'],
        ),
      ],
    );
  }
}

class _AgendaForm extends StatefulWidget {
  const _AgendaForm({
    super.key,
    required this.activityId,
    required this.agenda,
    required this.members,
  });

  final int activityId;
  final ActivityAgendaInfo agenda;
  final List<LiveUser> members;

  @override
  State<_AgendaForm> createState() => _AgendaFormState();
}

class _AgendaFormState extends State<_AgendaForm> {
  late final TextEditingController _result;
  String? _pencadang;
  String? _penyokong;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _result = TextEditingController(text: widget.agenda.result);
    if (widget.agenda.pencadang > 0) {
      _pencadang = '${widget.agenda.pencadang}';
    }
    if (widget.agenda.penyokong > 0) {
      _penyokong = '${widget.agenda.penyokong}';
    }
  }

  @override
  void dispose() {
    _result.dispose();
    super.dispose();
  }

  List<PickerOption> get _options => [
    for (final member in widget.members)
      PickerOption(
        value: '${member.id}',
        label: member.name,
        detail: member.mykad.isEmpty ? member.email : member.mykad,
      ),
  ];

  Future<void> submit() async {
    if (_busy) return;
    final user = AppSession.instance.user;
    if (user == null) return;
    final pencadang = int.tryParse(_pencadang ?? '') ?? 0;
    final penyokong = int.tryParse(_penyokong ?? '') ?? 0;
    final errors = <String, String>{};
    if (widget.agenda.wajibCadangSokong) {
      if (pencadang <= 0) errors['pencadang'] = 'Pilih pencadang.';
      if (penyokong <= 0) errors['penyokong'] = 'Pilih penyokong.';
      if (pencadang > 0 && pencadang == penyokong) {
        errors['penyokong'] = 'Pencadang dan penyokong mesti berlainan.';
      }
    }
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final agendas = await Api.saveActivityAgenda(
        user: user.id,
        id: widget.agenda.id,
        result: _result.text.trim(),
        pencadang: pencadang,
        penyokong: penyokong,
      );
      if (!mounted) return;
      Navigator.of(context).pop(agendas);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errors = error.errors;
        _error = error.message;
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
        if (widget.agenda.wajibCadangSokong)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(
              'Agenda ini memerlukan pencadang dan penyokong yang berlainan.',
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
            ),
          ),
        AppTextField(
          label: 'Keputusan / Catatan',
          hint: 'Rekod keputusan mesyuarat untuk agenda ini',
          controller: _result,
          maxLines: 4,
          errorText: _errors['result'],
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: widget.agenda.wajibCadangSokong
              ? 'Pencadang'
              : 'Pencadang (jika ada)',
          hint: 'Pilih pencadang',
          searchHint: 'Cari nama / MyKad...',
          value: _pencadang,
          errorText: _errors['pencadang'],
          options: _options,
          onChanged: (value) => setState(() {
            _pencadang = value;
            _errors = Map.of(_errors)..remove('pencadang');
          }),
        ),
        const SizedBox(height: 14),
        SearchPickerField(
          label: widget.agenda.wajibCadangSokong
              ? 'Penyokong'
              : 'Penyokong (jika ada)',
          hint: 'Pilih penyokong',
          searchHint: 'Cari nama / MyKad...',
          value: _penyokong,
          errorText: _errors['penyokong'],
          options: _options,
          onChanged: (value) => setState(() {
            _penyokong = value;
            _errors = Map.of(_errors)..remove('penyokong');
          }),
        ),
      ],
    );
  }
}

class _AgendaPerwakilanForm extends StatefulWidget {
  const _AgendaPerwakilanForm({
    super.key,
    required this.activityId,
    required this.localityId,
    required this.agendaId,
    required this.isNew,
    required this.qty,
    required this.initial,
  });

  final int activityId;
  final int localityId;
  final int agendaId;
  final bool isNew;
  final int qty;
  final List<ActivityMeetingCandidateInfo> initial;

  @override
  State<_AgendaPerwakilanForm> createState() => _AgendaPerwakilanFormState();
}

class _AgendaPerwakilanFormState extends State<_AgendaPerwakilanForm> {
  final _search = TextEditingController();
  final Map<int, ActivityMeetingCandidateInfo> _selected = {};
  List<ActivityMeetingCandidateInfo> _candidates = const [];
  Timer? _debounce;
  int _requestId = 0;
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _fieldError;

  @override
  void initState() {
    super.initState();
    for (final person in widget.initial) {
      _selected[person.id] = person;
    }
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final requestId = ++_requestId;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final list = await Api.activityMeetingCandidates(
        activity: widget.activityId,
        locality: widget.localityId,
        q: _search.text,
        forAgenda: true,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _candidates = list;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _loading = false;
        _error = 'Senarai ahli tidak dapat dimuatkan.';
      });
    }
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _load);
  }

  void _toggle(ActivityMeetingCandidateInfo candidate) {
    if (_selected.containsKey(candidate.id)) {
      setState(() {
        _selected.remove(candidate.id);
        _fieldError = null;
      });
      return;
    }
    if (_selected.length >= widget.qty) {
      setState(() {
        _fieldError = 'Maksimum ${widget.qty} perwakilan sahaja.';
      });
      return;
    }
    setState(() {
      _selected[candidate.id] = candidate;
      _fieldError = null;
    });
  }

  Future<void> submit() async {
    if (_busy) return;
    final user = AppSession.instance.user;
    if (user == null) return;
    if (_selected.length != widget.qty) {
      setState(() {
        _fieldError =
            'Pilih tepat ${widget.qty} ahli sebagai perwakilan (wajib).';
      });
      return;
    }
    final picks = _selected.values.toList(growable: false);
    if (widget.isNew) {
      Navigator.of(context).pop(picks);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _fieldError = null;
    });
    try {
      final agendas = await Api.saveActivityPerwakilan(
        user: user.id,
        agenda: widget.agendaId,
        people: [for (final person in picks) person.id],
      );
      if (!mounted) return;
      Navigator.of(context).pop(agendas);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
        _fieldError =
            error.errors['people'] ??
            error.errors['agenda_perwakilan'] ??
            error.errors['agenda'];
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
    Widget list;
    if (_loading) {
      list = const SizedBox(
        height: 160,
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
    } else if (_candidates.isEmpty) {
      list = Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          _search.text.trim().isEmpty
              ? 'Tiada ahli aktif dalam pertubuhan ini.'
              : 'Tiada ahli ditemui.',
          textAlign: TextAlign.center,
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
      );
    } else {
      list = ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 260),
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: _candidates.length,
          separatorBuilder: (_, _) => const Divider(height: 1),
          itemBuilder: (context, index) => _candidateRow(_candidates[index]),
        ),
      );
    }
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
        Text(
          'Pilih tepat ${widget.qty} ahli sebagai perwakilan '
          '(${_selected.length}/${widget.qty} dipilih).',
          style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.muted),
        ),
        if (_selected.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final person in _selected.values)
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 5, 5, 5),
                  decoration: BoxDecoration(
                    color: AppColors.brandTint,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(
                      color: AppColors.brand.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MemberAvatar(
                        name: person.name,
                        size: 22,
                        photoUrl: person.photoUrl,
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 170),
                        child: Text(
                          person.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(
                            fontSize: 11,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      InkWell(
                        onTap: () => _toggle(person),
                        borderRadius: BorderRadius.circular(99),
                        child: const Padding(
                          padding: EdgeInsets.all(3),
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: AppColors.danger,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        AppTextField(
          label: 'Cari ahli',
          hint: 'Nama / MyKad / e-mel / telefon',
          controller: _search,
          prefixIcon: Icons.search_rounded,
          onChanged: _onSearch,
          errorText: _fieldError,
          autofocus: true,
        ),
        const SizedBox(height: 10),
        list,
      ],
    );
  }

  Widget _candidateRow(ActivityMeetingCandidateInfo candidate) {
    final selected = _selected.containsKey(candidate.id);
    final detail = [
      if (candidate.roleName.isNotEmpty) candidate.roleName,
      if (candidate.mykad.isNotEmpty) candidate.mykad,
    ].join(' · ');
    return InkWell(
      onTap: () => _toggle(candidate),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandTint : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.brand : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            MemberAvatar(
              name: candidate.name,
              size: 36,
              photoUrl: candidate.photoUrl,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    candidate.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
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
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 19,
              color: selected ? AppColors.brand : AppColors.faint,
            ),
          ],
        ),
      ),
    );
  }
}

class _AttendanceStatusForm extends StatefulWidget {
  const _AttendanceStatusForm({
    super.key,
    required this.activityId,
    required this.attendee,
  });

  final int activityId;
  final ActivityAttendee attendee;

  @override
  State<_AttendanceStatusForm> createState() => _AttendanceStatusFormState();
}

class _AttendanceStatusFormState extends State<_AttendanceStatusForm> {
  static const _statuses = ['MAYBE', 'HADIR', 'TIDAK HADIR'];

  final _excuse = TextEditingController();
  String _status = 'MAYBE';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_statuses.contains(widget.attendee.status)) {
      _status = widget.attendee.status;
    }
    _excuse.text = widget.attendee.excuse;
  }

  @override
  void dispose() {
    _excuse.dispose();
    super.dispose();
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'HADIR':
        return 'Hadir';
      case 'TIDAK HADIR':
        return 'Tidak Hadir';
      default:
        return 'Mungkin';
    }
  }

  Future<void> submit() async {
    if (_busy) return;
    final user = AppSession.instance.user;
    if (user == null) return;
    if (!_statuses.contains(_status)) {
      setState(() => _errors = const {'status': 'Pilih status kehadiran.'});
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final hadir = await Api.updateAttendanceStatus(
        user: user.id,
        activity: widget.activityId,
        id: widget.attendee.id,
        status: _status,
        excuse: _excuse.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(hadir);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _errors = error.errors;
        _error = error.message;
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
        SearchPickerField(
          label: 'Status',
          hint: 'Pilih status',
          searchHint: 'Cari status...',
          value: _status,
          errorText: _errors['status'],
          options: [
            for (final status in _statuses)
              PickerOption(value: status, label: _statusLabel(status)),
          ],
          onChanged: (value) => setState(() {
            _status = value ?? _status;
            _errors = Map.of(_errors)..remove('status');
          }),
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Sebab / Alasan',
          hint: 'Contoh: Tugas rasmi (pilihan)',
          controller: _excuse,
          maxLines: 2,
          errorText: _errors['excuse'],
        ),
      ],
    );
  }
}
