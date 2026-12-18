import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../widgets/activity_status.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';

class AktivitiPage extends StatefulWidget {
  const AktivitiPage({
    super.key,
    required this.onCreate,
    required this.onEdit,
    this.group = 'AKTIVITI',
    this.initialStart,
    this.initialEnd,
  });

  final VoidCallback onCreate;
  final ValueChanged<ActivityInfo> onEdit;
  final String group;
  final String? initialStart;
  final String? initialEnd;

  @override
  State<AktivitiPage> createState() => _AktivitiPageState();
}

class _AktivitiPageState extends State<AktivitiPage> {
  List<ActivityInfo> _items = const [];
  List<LokalitiInfo> _lokaliti = const [];
  List<ActivityTypeInfo> _activityTypes = const [];
  bool _loading = true;
  String? _error;

  String? _start;
  String? _end;
  String _status = '';
  String _type = '';
  int _lokalitiId = 0;
  final _search = TextEditingController();
  String _query = '';

  LiveUser? get _user => AppSession.instance.user;

  bool get _isMesyuarat => widget.group == 'MESYUARAT';
  String get _noun => _isMesyuarat ? 'Mesyuarat' : 'Aktiviti';
  String get _nounLower => _isMesyuarat ? 'mesyuarat' : 'aktiviti';

  bool get _isManagement {
    final type = _user?.type ?? '';
    return const ['ADMIN', 'MANAGER', 'STAFF'].contains(type);
  }

  bool get _hasFilter =>
      _start != null || _end != null || _type.isNotEmpty || _lokalitiId > 0;

  bool get _typesGrouped => _activityTypes.any((item) => item.group.isNotEmpty);

  List<ActivityInfo> get _groupItems {
    if (!_typesGrouped) return _items;
    final ids = {
      for (final item in _activityTypes)
        if (item.group.toUpperCase() == widget.group) '${item.id}',
    };
    return _items
        .where((activity) => ids.contains(activity.type))
        .toList(growable: false);
  }

  List<ActivityInfo> get _queryItems {
    final items = _groupItems;
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return items;
    bool hit(ActivityInfo activity) =>
        activity.name.toLowerCase().contains(q) ||
        activity.refNo.toLowerCase().contains(q) ||
        activity.venue.toLowerCase().contains(q) ||
        activity.lokalitiShortName.toLowerCase().contains(q) ||
        activity.typeName.toLowerCase().contains(q);
    return items.where(hit).toList(growable: false);
  }

  List<ActivityInfo> get _visibleItems {
    final items = _queryItems;
    if (_status.isEmpty) return items;
    return items
        .where((activity) => activity.status == _status)
        .toList(growable: false);
  }

  List<PickerOption> get _typeOptions {
    final hasGroup = _activityTypes.any((item) => item.group.isNotEmpty);
    final items = hasGroup
        ? _activityTypes.where(
            (item) => item.group.toUpperCase() == widget.group,
          )
        : _activityTypes;
    return [
      for (final item in items)
        PickerOption(value: '${item.id}', label: item.name, detail: item.iso),
    ];
  }

  @override
  void initState() {
    super.initState();
    _start = widget.initialStart;
    _end = widget.initialEnd;
    _loadLokaliti();
    _init();
  }

  Future<void> _init() async {
    await _loadActivityTypes();
    if (!mounted) return;
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadActivityTypes() async {
    try {
      final list = await Api.activityTypes();
      if (!mounted) return;
      setState(() => _activityTypes = list);
    } catch (_) {
      // Filter keeps the "Semua jenis" option when types are unavailable.
    }
  }

  Future<void> _loadLokaliti() async {
    try {
      final list = await Api.lokaliti(user: _user?.id);
      if (!mounted) return;
      setState(() => _lokaliti = list);
    } catch (_) {
      // Filter picker stays empty; listing still works without it.
    }
  }

  Future<void> _load() async {
    final user = _user;
    if (user == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await Api.activities(
        user: user.id,
        start: _start,
        end: _end,
        type: _type.isEmpty ? null : _type,
        lokaliti: _lokalitiId > 0 ? _lokalitiId : null,
      );
      if (!mounted) return;
      setState(() {
        _items = list;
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
        _error = 'Senarai $_nounLower tidak dapat dimuatkan.';
        _loading = false;
      });
    }
  }

  void _openNew() {
    widget.onCreate();
  }

  void _openEdit(ActivityInfo activity) {
    widget.onEdit(activity);
  }

  void _resetFilters() {
    setState(() {
      _start = null;
      _end = null;
      _type = '';
      _lokalitiId = 0;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: _isMesyuarat
              ? 'Mesyuarat · Agenda & Kehadiran'
              : 'Aktiviti · Program & Kehadiran',
          title: _noun,
          subtitle: _isManagement
              ? (_isMesyuarat
                    ? 'Jadual dan urus mesyuarat AJK, agung serta penyelarasan pertubuhan beserta kehadiran.'
                    : 'Rancang program komuniti, pantau penyertaan ahli dan urus kehadiran mengikut pertubuhan.')
              : '$_noun pertubuhan anda dan pertubuhan induk dalam tempoh yang dipilih.',
          actions: [
            ListingExportButtons(
              title: 'Senarai $_noun',
              headers: () => [
                'Rujukan',
                _noun,
                'Jenis',
                'Pertubuhan',
                'Tarikh Mula',
                'Tarikh Tamat',
                'Hadir',
                'Status',
              ],
              rows: () => [
                for (final item in _visibleItems)
                  [
                    item.refNo,
                    item.name,
                    item.typeLabel,
                    item.lokalitiName,
                    item.startScheduleLabel,
                    item.endScheduleLabel,
                    '${item.hadir}',
                    activityStatusLabel(item.status),
                  ],
              ],
            ),
            if (_isManagement)
              PrimaryButton(
                label: '$_noun Baharu',
                icon: Icons.add_rounded,
                onTap: _openNew,
              ),
          ],
        ),
        const SizedBox(height: 22),
        _filterCard(),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Senarai $_noun',
          trailing: Text(
            _loading && _items.isEmpty
                ? 'Memuatkan...'
                : '${_visibleItems.length} $_nounLower',
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _statusTabs(),
              if (_loading && _items.isNotEmpty) ...[
                const LinearProgressIndicator(minHeight: 2),
                const SizedBox(height: 12),
              ],
              if (_error != null) ...[
                InfoBanner(
                  text: _error!,
                  icon: Icons.error_outline_rounded,
                  tone: StatusTone.danger,
                  action: GhostButton(
                    label: 'Cuba lagi',
                    small: true,
                    onTap: _load,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (_loading && _items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                )
              else if (_visibleItems.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 42),
                  child: Center(
                    child: Column(
                      children: [
                        Text(
                          'Tiada $_nounLower ditemui.',
                          style: T.h3.copyWith(
                            fontSize: 13,
                            color: AppColors.inkSoft,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Cuba laraskan tapisan atau daftar $_nounLower baharu.',
                          textAlign: TextAlign.center,
                          style: T.bodySm.copyWith(
                            fontSize: 11.5,
                            color: AppColors.faint,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SimpleTable(
                  columns: [
                    const TableCol('Rujukan', flex: 2),
                    TableCol(_noun, flex: 4),
                    const TableCol('Pertubuhan', flex: 3),
                    const TableCol('Tarikh', flex: 2),
                    const TableCol('Hadir', flex: 1, align: TextAlign.right),
                  ],
                  rows: [for (final activity in _visibleItems) _row(activity)],
                  onRowTap: (index) => _openEdit(_visibleItems[index]),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _row(ActivityInfo activity) {
    final daysToStart = activity.daysToStart;
    return [
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _openEdit(activity),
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
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                activity.startScheduleLabel,
                style: T.bodySm.copyWith(
                  fontSize: 11.5,
                  color: AppColors.inkSoft,
                  height: 1.4,
                ),
              ),
              if (daysToStart != null && daysToStart >= 0)
                StatusChip(
                  label: daysToStart == 0
                      ? 'Hari ini'
                      : '$daysToStart hari lagi',
                  tone: daysToStart < 3
                      ? StatusTone.danger
                      : StatusTone.neutral,
                  showDot: daysToStart < 3,
                  blinkDot: daysToStart < 3,
                  fontSize: 9,
                ),
            ],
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

  Widget _statusTabs() {
    final entries = [
      const MapEntry('', 'Semua'),
      for (final status in kActivityStatuses)
        MapEntry(status, activityStatusLabel(status)),
    ];
    final counts = _queryItems;
    int countFor(String key) => key.isEmpty
        ? counts.length
        : counts.where((activity) => activity.status == key).length;
    final tabs = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final entry in entries)
          _statusTab(entry.key, entry.value, countFor(entry.key)),
      ],
    );
    final search = SearchBox(
      hint: 'Cari $_nounLower...',
      controller: _search,
      onChanged: (value) => setState(() => _query = value),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 720) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [tabs, const SizedBox(height: 10), search],
            );
          }
          return Row(
            children: [
              Expanded(child: tabs),
              const SizedBox(width: 16),
              SizedBox(width: 260, child: search),
            ],
          );
        },
      ),
    );
  }

  Widget _statusTab(String key, String label, int count) {
    final active = _status == key;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() => _status = key);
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

  Widget _filterCard() {
    return SectionCard(
      title: 'Tapis $_noun',
      trailing: _hasFilter
          ? GhostButton(
              label: 'Set semula',
              icon: Icons.filter_alt_off_outlined,
              small: true,
              onTap: _resetFilters,
            )
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final startField = DatePickerField(
            label: 'Tarikh Mula',
            value: _start,
            onChanged: (value) {
              setState(() => _start = value);
              _load();
            },
          );
          final endField = DatePickerField(
            label: 'Tarikh Akhir',
            value: _end,
            onChanged: (value) {
              setState(() => _end = value);
              _load();
            },
          );
          final typeField = SearchPickerField(
            label: _isMesyuarat ? 'Jenis mesyuarat' : 'Jenis aktiviti',
            hint: 'Semua jenis',
            searchHint: 'Cari jenis...',
            value: _type,
            options: [
              const PickerOption(value: '', label: 'Semua jenis'),
              ..._typeOptions,
            ],
            onChanged: (value) {
              setState(() => _type = value ?? '');
              _load();
            },
          );
          final lokalitiField = SearchPickerField(
            label: 'Pertubuhan',
            hint: 'Semua pertubuhan',
            searchHint: 'Cari pertubuhan...',
            value: _lokalitiId > 0 ? '$_lokalitiId' : '',
            options: [
              const PickerOption(value: '', label: 'Semua pertubuhan'),
              for (final item in _lokaliti)
                PickerOption(
                  value: '${item.id}',
                  label: item.shortName,
                  detail: item.typeName,
                ),
            ],
            onChanged: (value) {
              setState(() => _lokalitiId = int.tryParse(value ?? '') ?? 0);
              _load();
            },
          );

          if (constraints.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                startField,
                const SizedBox(height: 14),
                endField,
                const SizedBox(height: 14),
                typeField,
                const SizedBox(height: 14),
                lokalitiField,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: startField),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: endField),
              const SizedBox(width: 12),
              Expanded(flex: 3, child: typeField),
              const SizedBox(width: 12),
              Expanded(flex: 5, child: lokalitiField),
            ],
          );
        },
      ),
    );
  }
}
