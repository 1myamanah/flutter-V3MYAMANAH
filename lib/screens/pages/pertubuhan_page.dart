import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/listing_export.dart';
import '../../widgets/common.dart';
import 'pertubuhan_detail_page.dart';

const _pertubuhanLevels = ['NASIONAL', 'NEGERI', 'KAWASAN', 'CAWANGAN'];

int _pertubuhanRank(String name) {
  final index = _pertubuhanLevels.indexOf(name.toUpperCase());
  return index < 0 ? _pertubuhanLevels.length : index;
}

String _titleCase(String value) {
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

class PertubuhanPage extends StatefulWidget {
  const PertubuhanPage({super.key});

  @override
  State<PertubuhanPage> createState() => _PertubuhanPageState();
}

class _PertubuhanPageState extends State<PertubuhanPage> {
  List<LokalitiInfo>? _lokaliti;
  List<LokalitiTypeInfo> _types = const [];
  bool _loading = false;
  bool _failed = false;

  String _type = '';
  String _query = '';
  int _negeriId = 0;
  int _kawasanId = 0;
  int _cawanganId = 0;
  LokalitiInfo? _detail;
  bool _creating = false;
  final _search = TextEditingController();

  bool get _live => AppSession.instance.isLive;
  List<LokalitiInfo> get _rows => _lokaliti ?? const <LokalitiInfo>[];

  @override
  void initState() {
    super.initState();
    if (_live) _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final lokaliti = await Api.lokaliti();
      final types = await Api.lokalitiTypes();
      if (!mounted) return;
      setState(() {
        _lokaliti = lokaliti;
        _types = types;
        _loading = false;
        _pruneFilters();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  void _pruneFilters() {
    bool exists(int id, String type) =>
        _rows.any((l) => l.id == id && l.typeName.toUpperCase() == type);
    if (_negeriId > 0 && !exists(_negeriId, 'NEGERI')) _negeriId = 0;
    if (_kawasanId > 0 && !exists(_kawasanId, 'KAWASAN')) _kawasanId = 0;
    if (_cawanganId > 0 && !exists(_cawanganId, 'CAWANGAN')) _cawanganId = 0;
  }

  Map<int, LokalitiInfo> get _byId => {for (final l in _rows) l.id: l};

  bool _inChain(LokalitiInfo item, int ancestorId) {
    LokalitiInfo? current = item;
    final byId = _byId;
    for (var guard = 0; current != null && guard < 16; guard++) {
      if (current.id == ancestorId) return true;
      if (current.parentId <= 0) return false;
      current = byId[current.parentId];
    }
    return false;
  }

  bool _matchesStatusGeo(LokalitiInfo item) {
    if (_negeriId > 0 && !_inChain(item, _negeriId)) return false;
    if (_kawasanId > 0 && !_inChain(item, _kawasanId)) return false;
    if (_cawanganId > 0 && !_inChain(item, _cawanganId)) return false;
    final q = _query.trim().toLowerCase();
    if (q.isNotEmpty) {
      final hay =
          '${item.shortName} ${item.rosRef} ${item.parentShortName} ${item.typeName}'
              .toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }

  bool _matchesFilters(LokalitiInfo item) {
    if (!_matchesStatusGeo(item)) return false;
    if (_type.isNotEmpty && item.typeName.toUpperCase() != _type) return false;
    return true;
  }

  List<LokalitiInfo> get _filtered => _rows.where(_matchesFilters).toList();

  /// Rows after status/location filters but before the type tab, so tab badges
  /// reflect the other active filters.
  List<LokalitiInfo> get _filteredBeforeType =>
      _rows.where(_matchesStatusGeo).toList();

  List<String> get _tabTypes {
    final names = <String>{};
    for (final type in _types) {
      if (type.name.isNotEmpty) names.add(type.name.toUpperCase());
    }
    for (final l in _rows) {
      if (l.typeName.isNotEmpty) names.add(l.typeName.toUpperCase());
    }
    final ordered = names.toList()
      ..sort((a, b) {
        final byRank = _pertubuhanRank(a).compareTo(_pertubuhanRank(b));
        return byRank != 0 ? byRank : a.compareTo(b);
      });
    return ordered;
  }

  int _countForType(String type) => _filteredBeforeType
      .where((l) => type.isEmpty || l.typeName.toUpperCase() == type)
      .length;

  List<LokalitiInfo> get _displayRows {
    final rows = _filtered;
    rows.sort((a, b) {
      final byRank = _pertubuhanRank(a.typeName)
          .compareTo(_pertubuhanRank(b.typeName));
      return byRank != 0 ? byRank : a.id.compareTo(b.id);
    });
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    if (detail != null) {
      return PertubuhanDetailPage(
        lokaliti: detail,
        all: _rows,
        types: _types,
        onClose: () => setState(() => _detail = null),
        onUpdated: _load,
        onDeleted: _load,
      );
    }
    if (_creating) {
      return PertubuhanCreatePage(
        all: _rows,
        types: _types,
        onClose: () => setState(() => _creating = false),
        onCreated: () {
          setState(() => _creating = false);
          _load();
        },
      );
    }
    final rows = _displayRows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Pertubuhan · Rangkaian Pertubuhan',
          title: 'Pertubuhan',
          subtitle: 'Daftar pertubuhan berdaftar ROS dan rangkaian pertubuhan — tapis mengikut negeri, kawasan dan cawangan.',
          actions: [
            ListingExportButtons(
              title: 'Senarai Pertubuhan',
              headers: () => const [
                'Rujukan ROS',
                'Jenis',
                'Nama Pertubuhan',
                'Nama Pendek',
                'Induk',
                'No. Telefon',
                'E-mel',
                'Pimpinan',
                'Ahli',
              ],
              rows: () => [
                for (final item in _displayRows)
                  [
                    item.rosRef,
                    item.typeName.isEmpty ? '-' : _titleCase(item.typeName),
                    item.name,
                    item.name2,
                    item.parentShortName.isEmpty ? '-' : item.parentShortName,
                    item.tel,
                    item.email,
                    '${item.pimpinan}',
                    '${item.ahli}',
                  ],
              ],
            ),
            PrimaryButton(
              label: 'Daftar Pertubuhan Baru',
              icon: Icons.add_business_rounded,
              onTap: _openDaftar,
            ),
          ],
        ),
        const SizedBox(height: 22),
        SectionCard(
          title: 'Senarai Pertubuhan',
          trailing: Text(
            '${rows.length} dipaparkan',
            style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _typeTabs(),
              const SizedBox(height: 14),
              _filterRow(),
              const SizedBox(height: 18),
              _content(rows),
            ],
          ),
        ),
      ],
    );
  }

  Widget _typeTabs() {
    final tabs = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _typeTab('', 'Semua', _countForType('')),
        for (final type in _tabTypes)
          _typeTab(type, _titleCase(type), _countForType(type)),
      ],
    );
    final search = SearchBox(
      hint: 'Cari nama, ROS ref, induk...',
      controller: _search,
      onChanged: (value) => setState(() => _query = value),
    );
    return LayoutBuilder(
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
    );
  }

  Widget _typeTab(String key, String label, int count) {
    final active = _type == key;
    return GestureDetector(
      onTap: () {
        if (active) return;
        setState(() => _type = key);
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

  Widget _filterRow() {
    final negeri = SearchPickerField(
      label: 'Negeri',
      hint: 'Semua Negeri',
      searchHint: 'Cari negeri...',
      value: _negeriId > 0 ? '$_negeriId' : '',
      options: [
        const PickerOption(value: '', label: 'Semua Negeri'),
        for (final l in _rows.where(
          (l) => l.typeName.toUpperCase() == 'NEGERI',
        ))
          PickerOption(value: '${l.id}', label: l.shortName, detail: l.rosRef),
      ],
      onChanged: (value) => setState(() {
        _negeriId = int.tryParse(value ?? '') ?? 0;
        _kawasanId = 0;
        _cawanganId = 0;
      }),
    );
    final kawasan = SearchPickerField(
      label: 'Kawasan',
      hint: 'Semua Kawasan',
      searchHint: 'Cari kawasan...',
      value: _kawasanId > 0 ? '$_kawasanId' : '',
      options: [
        const PickerOption(value: '', label: 'Semua Kawasan'),
        for (final l in _rows.where(
          (l) =>
              l.typeName.toUpperCase() == 'KAWASAN' &&
              (_negeriId <= 0 || l.parentId == _negeriId),
        ))
          PickerOption(value: '${l.id}', label: l.shortName, detail: l.rosRef),
      ],
      onChanged: (value) => setState(() {
        _kawasanId = int.tryParse(value ?? '') ?? 0;
        _cawanganId = 0;
      }),
    );
    final cawangan = SearchPickerField(
      label: 'Cawangan',
      hint: 'Semua Cawangan',
      searchHint: 'Cari cawangan...',
      value: _cawanganId > 0 ? '$_cawanganId' : '',
      options: [
        const PickerOption(value: '', label: 'Semua Cawangan'),
        for (final l in _rows.where(
          (l) =>
              l.typeName.toUpperCase() == 'CAWANGAN' &&
              (_kawasanId <= 0 || l.parentId == _kawasanId),
        ))
          PickerOption(value: '${l.id}', label: l.shortName, detail: l.rosRef),
      ],
      onChanged: (value) =>
          setState(() => _cawanganId = int.tryParse(value ?? '') ?? 0),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 860) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: negeri),
              const SizedBox(width: 12),
              Expanded(child: kawasan),
              const SizedBox(width: 12),
              Expanded(child: cawangan),
            ],
          );
        }
        if (constraints.maxWidth >= 560) {
          return Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: negeri),
                  const SizedBox(width: 12),
                  Expanded(child: kawasan),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cawangan),
                  const SizedBox(width: 12),
                  const Expanded(child: SizedBox()),
                ],
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            negeri,
            const SizedBox(height: 12),
            kawasan,
            const SizedBox(height: 12),
            cawangan,
          ],
        );
      },
    );
  }

  Widget _content(List<LokalitiInfo> rows) {
    if (!_live) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 26),
        child: InfoBanner(
          text: 'Senarai pertubuhan dipaparkan selepas log masuk ke pelayan MYAMANAH.',
        ),
      );
    }
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.4,
              color: AppColors.brand,
            ),
          ),
        ),
      );
    }
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const InfoBanner(
              text: 'Gagal memuatkan senarai pertubuhan daripada pelayan.',
            ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: GhostButton(
                label: 'Cuba Semula',
                icon: Icons.refresh_rounded,
                small: true,
                onTap: _load,
              ),
            ),
          ],
        ),
      );
    }
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 34),
        child: Column(
          children: [
            const Icon(
              Icons.apartment_outlined,
              size: 30,
              color: AppColors.faint,
            ),
            const SizedBox(height: 10),
            Text(
              'Tiada pertubuhan sepadan dengan tapisan dipilih.',
              textAlign: TextAlign.center,
              style: T.bodySm.copyWith(fontSize: 12, color: AppColors.muted),
            ),
          ],
        ),
      );
    }
    return SimpleTable(
      minWidth: 1080,
      columns: const [
        TableCol('ROS Ref No', flex: 3),
        TableCol('Type', flex: 2),
        TableCol('Pertubuhan', flex: 7),
        TableCol('Induk', flex: 3),
        TableCol('Tel / E-mel', flex: 4),
        TableCol('Pimpinan', flex: 2, align: TextAlign.center),
        TableCol('Ahli', flex: 2, align: TextAlign.center),
      ],
      rows: [
        for (final l in rows)
          [
            _rosCell(l),
            _typeCell(l),
            _nameCell(l),
            Text(
              l.parentShortName.isEmpty ? '—' : l.parentShortName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: AppColors.muted,
                height: 1.35,
              ),
            ),
            _contactCell(l),
            Text(
              '${l.pimpinan}',
              style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
            ),
            Text(
              '${l.ahli}',
              style: T.label.copyWith(fontSize: 12, color: AppColors.ink),
            ),
          ],
      ],
    );
  }

  Widget _contactCell(LokalitiInfo l) {
    if (l.tel.isEmpty && l.email.isEmpty) {
      return Text(
        '—',
        style: T.body.copyWith(fontSize: 12, color: AppColors.faint),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (l.tel.isNotEmpty)
          Text(
            l.tel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.bodySm.copyWith(
              fontSize: 11.5,
              color: AppColors.ink,
              height: 1.3,
            ),
          ),
        if (l.tel.isNotEmpty && l.email.isNotEmpty) const SizedBox(height: 3),
        if (l.email.isNotEmpty)
          Text(
            l.email,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.muted,
              height: 1.3,
            ),
          ),
      ],
    );
  }

  Widget _nameCell(LokalitiInfo l) {
    final showFull = l.name2.isNotEmpty && l.name2 != l.name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.shortName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: T.label.copyWith(
            fontSize: 12,
            color: AppColors.ink,
            height: 1.35,
          ),
        ),
        if (showFull) ...[
          const SizedBox(height: 3),
          Text(
            l.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.bodySm.copyWith(
              fontSize: 10.5,
              color: AppColors.muted,
              height: 1.3,
            ),
          ),
        ],
      ],
    );
  }

  Widget _rosCell(LokalitiInfo l) {
    if (l.rosRef.isEmpty) {
      return Text(
        '—',
        style: T.body.copyWith(fontSize: 12, color: AppColors.faint),
      );
    }
    return LinkText(
      label: l.rosRef,
      color: AppColors.info,
      underline: true,
      onTap: () => _open(l),
    );
  }

  Widget _typeCell(LokalitiInfo l) {
    return StatusChip(
      label: l.typeName.isEmpty ? 'PERTUBUHAN' : l.typeName,
      tone: _typeTone(l.typeName),
      showDot: false,
    );
  }

  StatusTone _typeTone(String type) {
    switch (type.toUpperCase()) {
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

  void _open(LokalitiInfo lokaliti) {
    setState(() => _detail = lokaliti);
  }

  Future<void> _openDaftar() async {
    if (!_live) {
      showAppSnack(
        context,
        'Log masuk ke pelayan untuk mendaftar pertubuhan.',
        error: true,
      );
      return;
    }
    if (_types.isEmpty) {
      showAppSnack(
        context,
        'Jenis pertubuhan belum tersedia. Cuba muat semula.',
        error: true,
      );
      return;
    }
    setState(() => _creating = true);
  }
}
