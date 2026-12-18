import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'member_avatar.dart';

class IvoterCard extends StatefulWidget {
  const IvoterCard({
    super.key,
    required this.userId,
    required this.fallbackName,
    required this.fallbackMykad,
    this.photoUrl,
    this.sectionCard = false,
    this.reloadToken = 0,
  });

  final int userId;
  final String fallbackName;
  final String fallbackMykad;
  final String? photoUrl;
  final bool sectionCard;
  final int reloadToken;

  @override
  State<IvoterCard> createState() => _IvoterCardState();
}

class _IvoterCardState extends State<IvoterCard> {
  bool _loading = true;
  String? _error;
  IvoterRecord? _record;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant IvoterCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.reloadToken != widget.reloadToken) {
      _reload();
    }
  }

  Future<void> _load() async {
    try {
      final record = await Api.profileIvoter(user: widget.userId);
      if (!mounted) return;
      setState(() {
        _record = record;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _record = null;
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _record = null;
        _loading = false;
        _error = 'Maklumat iVoters tidak dapat dimuatkan.';
      });
    }
  }

  void _reload() {
    setState(() {
      _record = null;
      _loading = true;
      _error = null;
    });
    _load();
  }

  Widget _section(String title, Widget child) {
    return Container(
      padding: const EdgeInsets.fromLTRB(11, 9, 11, 11),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: T.micro.copyWith(
              fontSize: 9,
              letterSpacing: 0.9,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 7),
          child,
        ],
      ),
    );
  }

  Widget _tag(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.line),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: T.bodySm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
            TextSpan(
              text: value.isEmpty ? '—' : value,
              style: T.bodySm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.35,
                color: AppColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _withCode(String name, String code) {
    if (name.isEmpty && code.isEmpty) return '—';
    if (code.isEmpty) return name;
    if (name.isEmpty) return code;
    return '$name ($code)';
  }

  Widget _identity(IvoterRecord record) {
    final name = record.name.isEmpty ? widget.fallbackName : record.name;
    final mykad = record.kpBaru.isEmpty ? widget.fallbackMykad : record.kpBaru;
    final dob = formatApiDate(record.tarikhLahir);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        MemberAvatar(name: name, size: 54, photoUrl: widget.photoUrl),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: T.h3.copyWith(fontSize: 14.5, color: AppColors.ink),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 5,
                children: [
                  if (mykad.isNotEmpty)
                    StatusChip(
                      label: mykad,
                      tone: StatusTone.neutral,
                      showDot: false,
                      fontSize: 10,
                    ),
                  StatusChip(
                    label: 'TARIKH LAHIR : $dob',
                    tone: StatusTone.neutral,
                    showDot: false,
                    fontSize: 10,
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<String> _culaStatuses(IvoterRecord record) {
    final seen = <String>{};
    final statuses = <String>[];
    for (final culaan in record.culaans) {
      for (final status in culaan.statuses) {
        final label = status.trim();
        if (label.isNotEmpty && seen.add(label)) statuses.add(label);
      }
    }
    return statuses;
  }

  Widget _statusBadge(String status) {
    return StatusChip(
      label: status,
      tone: StatusTone.brand,
      showDot: false,
      fontSize: 10,
    );
  }

  Widget _votingSection(IvoterRecord record) {
    final voting = record.votingInfo.where((item) => !item.isEmpty).toList();
    final statuses = _culaStatuses(record);
    return _section(
      'VOTING INFO',
      voting.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tiada maklumat undian.',
                  style: T.bodySm.copyWith(
                    fontSize: 11,
                    color: AppColors.faint,
                  ),
                ),
                if (statuses.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 5,
                    children: [for (final status in statuses) _statusBadge(status)],
                  ),
                ],
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < voting.length; i++) ...[
                  if (i > 0) const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _tag('No. Rumah', voting[i].noRumah),
                      _tag('No. Siri', voting[i].noSiri),
                      _tag('No. Saluran', voting[i].noSaluran),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _tag('PM ID', voting[i].pmId),
                          if (i == 0)
                            for (final status in statuses) _statusBadge(status),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  Widget _lokalitiSection(IvoterRecord record) {
    return _section(
      'LOKALITI VOTER',
      record.lokaliti.isEmpty
          ? Text(
              'Tiada maklumat lokaliti voter.',
              style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < record.lokaliti.length; i++) ...[
                  if (i > 0)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Divider(height: 1, color: AppColors.line),
                    ),
                  _row(
                    'Negeri',
                    record.lokaliti[i].negeriName.isEmpty
                        ? '—'
                        : record.lokaliti[i].negeriName,
                  ),
                  _row(
                    'Parlimen',
                    _withCode(
                      record.lokaliti[i].parlimenName,
                      record.lokaliti[i].parlimenKod,
                    ),
                  ),
                  _row(
                    'DUN',
                    _withCode(
                      record.lokaliti[i].dunName,
                      record.lokaliti[i].dunKod,
                    ),
                  ),
                  _row(
                    'DM',
                    _withCode(
                      record.lokaliti[i].dmName,
                      record.lokaliti[i].dmKod,
                    ),
                  ),
                  _row(
                    'Lokaliti',
                    _withCode(
                      record.lokaliti[i].lokalitiName,
                      record.lokaliti[i].lokalitiKod,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _details(IvoterRecord record) {
    final voting = _votingSection(record);
    final lokaliti = _lokalitiSection(record);
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              voting,
              const SizedBox(height: 8),
              lokaliti,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 4, child: voting),
            const SizedBox(width: 10),
            Expanded(flex: 8, child: lokaliti),
          ],
        );
      },
    );
  }

  Widget _body() {
    final record = _record;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 14),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _error!,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: GhostButton(label: 'Cuba lagi', small: true, onTap: _reload),
          ),
        ],
      );
    }
    if (record == null) {
      return Text(
        'Rekod iVoters tidak ditemui.',
        style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _identity(record),
        const SizedBox(height: 14),
        const Divider(height: 1, color: AppColors.line),
        const SizedBox(height: 14),
        _details(record),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.sectionCard) {
      return SectionCard(
        header: Text(
          'MAKLUMAT iVOTERS',
          style: T.micro.copyWith(
            fontSize: 10,
            letterSpacing: 1.1,
            color: AppColors.ink,
          ),
        ),
        child: _body(),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'MAKLUMAT iVOTERS',
            style: T.micro.copyWith(
              fontSize: 10,
              letterSpacing: 1.1,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          _body(),
        ],
      ),
    );
  }
}
