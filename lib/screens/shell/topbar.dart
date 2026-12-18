import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/member_avatar.dart';
import '../nav.dart';
import '../pages/notifikasi_page.dart';

class AppTopbar extends StatefulWidget {
  const AppTopbar({
    super.key,
    required this.page,
    required this.mobile,
    required this.onOpenMenu,
    required this.onNavigate,
    this.onScopeChanged,
  });

  final AppPage page;
  final bool mobile;
  final VoidCallback onOpenMenu;
  final ValueChanged<AppPage> onNavigate;
  final VoidCallback? onScopeChanged;

  @override
  State<AppTopbar> createState() => _AppTopbarState();
}

class _AppTopbarState extends State<AppTopbar> {
  final _notiCtrl = MenuController();
  final _settingsCtrl = MenuController();
  final _scopeCtrl = MenuController();
  List<NotiInfo> _noti = const [];
  List<PertubuhanScope> _scopes = const [];
  String _scopeQuery = '';
  bool _notiLoading = true;
  bool _hideSemua = false;

  int get _notiUnread => _noti.where((n) => !n.read).length;

  @override
  void initState() {
    super.initState();
    _loadNoti();
    _loadScopes();
  }

  PertubuhanScope _scopeOfRow(LokalitiInfo row) {
    return PertubuhanScope(
      id: row.id,
      name: row.name,
      shortName: row.name2,
      typeName: row.typeName,
    );
  }

  bool _isLeaderRole(String role) {
    final value = role.toUpperCase();
    return value.contains('SETIAUSAHA') ||
        value.contains('PENGERUSI') ||
        value.contains('BENDAHARI');
  }

  LokalitiInfo? _pickNasional(List<LokalitiInfo> rows) {
    final nasional = rows
        .where((row) => row.typeName.toUpperCase() == 'NASIONAL')
        .toList();
    if (nasional.isEmpty) {
      final roots = rows.where((row) => row.parentId == 0).toList();
      return roots.isEmpty ? null : roots.first;
    }
    for (final row in nasional) {
      final hay = '${row.name} ${row.name2}'.toUpperCase();
      if (hay.contains('AMANAH')) return row;
    }
    return nasional.first;
  }

  Future<void> _loadScopes() async {
    final session = AppSession.instance.user;
    if (session == null) return;
    final management = session.isTeamManagement;
    var options = <PertubuhanScope>[];
    PertubuhanScope? defaultScope;
    try {
      List<LokalitiMembership> memberships = const [];
      try {
        final profile = await Api.profileLokaliti(user: session.id);
        memberships = profile.lokalitis;
      } catch (_) {}
      LokalitiMembership? leader;
      for (final m in memberships) {
        if (_isLeaderRole(m.roleName)) {
          leader = m;
          break;
        }
      }
      if (management) {
        final rows = await Api.lokaliti(user: session.id);
        options = [for (final row in rows) _scopeOfRow(row)];
        final root = _pickNasional(rows);
        if (root != null) {
          defaultScope = _scopeOfRow(root);
        } else if (options.isNotEmpty) {
          defaultScope = options.first;
        }
        if (leader != null) {
          final byId = {for (final row in rows) row.id: row};
          final own = byId[leader.id];
          final parentId = own?.parentId ?? 0;
          if (parentId > 0) {
            final parentRow = byId[parentId];
            final parent = parentRow != null
                ? _scopeOfRow(parentRow)
                : PertubuhanScope(
                    id: parentId,
                    name: own?.parentName ?? '',
                    shortName: own?.parentName2 ?? '',
                    typeName: '',
                  );
            if (!options.any((option) => option.id == parent.id)) {
              options.add(parent);
            }
            defaultScope = parent;
          } else if (own != null) {
            defaultScope = _scopeOfRow(own);
          }
        }
      } else {
        options = [
          for (final m in memberships)
            PertubuhanScope(
              id: m.id,
              name: m.name,
              shortName: m.name2,
              typeName: m.typeName,
            ),
        ];
        if (leader != null) {
          final rows = await Api.lokaliti(user: session.id);
          final byId = {for (final row in rows) row.id: row};
          final own = byId[leader.id];
          final parentId = own?.parentId ?? 0;
          if (parentId > 0) {
            final parentRow = byId[parentId];
            final parent = parentRow != null
                ? _scopeOfRow(parentRow)
                : PertubuhanScope(
                    id: parentId,
                    name: own?.parentName ?? '',
                    shortName: own?.parentName2 ?? '',
                    typeName: '',
                  );
            if (!options.any((option) => option.id == parent.id)) {
              options.add(parent);
            }
            defaultScope = parent;
          } else if (options.isNotEmpty) {
            defaultScope = options.firstWhere(
              (option) => option.id == leader!.id,
              orElse: () => options.first,
            );
          }
        }
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _scopes = options;
      _hideSemua = management;
    });
    if (AppSession.instance.scope == null && defaultScope != null) {
      AppSession.instance.setScope(defaultScope);
      widget.onScopeChanged?.call();
    }
  }

  void _applyScope(PertubuhanScope? scope) {
    _scopeCtrl.close();
    AppSession.instance.setScope(scope);
    widget.onScopeChanged?.call();
  }

  Future<void> _loadNoti() async {
    final session = AppSession.instance.user;
    if (session == null) {
      if (mounted) setState(() => _notiLoading = false);
      return;
    }
    try {
      final items = await Api.myNotifications(user: session.id);
      if (!mounted) return;
      setState(() {
        _noti = items;
        _notiLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _notiLoading = false);
    }
  }

  Future<void> _openNoti(NotiInfo notification) async {
    _notiCtrl.close();
    await showNotiDetailDialog(context, notification);
    if (mounted) _loadNoti();
  }

  MenuStyle _menuStyle() {
    return MenuStyle(
      backgroundColor: const WidgetStatePropertyAll(Colors.white),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      elevation: const WidgetStatePropertyAll(16),
      padding: const WidgetStatePropertyAll(EdgeInsets.all(7)),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.line),
        ),
      ),
    );
  }

  void _toggle(MenuController controller) {
    if (controller.isOpen) {
      controller.close();
      return;
    }
    for (final other in [_notiCtrl, _settingsCtrl, _scopeCtrl]) {
      if (other != controller) other.close();
    }
    controller.open();
  }

  void _go(AppPage page) {
    _notiCtrl.close();
    _settingsCtrl.close();
    _scopeCtrl.close();
    widget.onNavigate(page);
  }

  @override
  Widget build(BuildContext context) {
    final user = AppSession.instance.user;
    final name = user?.name ?? 'Ahmad Faizal';
    final role = user?.typeLabel ?? 'Pentadbir';
    final scope = AppSession.instance.scope;
    return Container(
      height: 74,
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(bottom: BorderSide(color: AppColors.line)),
        boxShadow: [
          BoxShadow(
            color: AppColors.ink.withValues(alpha: 0.02),
            blurRadius: 8,
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(horizontal: widget.mobile ? 12 : 26),
      child: Row(
        children: [
          if (widget.mobile) ...[
            _MobileMenuButton(onTap: widget.onOpenMenu),
            const SizedBox(width: 10),
          ],
          if (!widget.mobile) ...[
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
              widget.page.label,
              style: T.micro.copyWith(fontSize: 9.5, color: AppColors.ink),
            ),
          ] else
            Expanded(
              child: Text(
                widget.page.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.micro.copyWith(fontSize: 10, color: AppColors.ink),
              ),
            ),
          const Spacer(),
          if (_scopes.isNotEmpty) ...[
            if (widget.mobile)
              MenuAnchor(
                controller: _scopeCtrl,
                alignmentOffset: const Offset(-200, 8),
                style: _menuStyle(),
                menuChildren: [_scopeMenu()],
                builder: (context, controller, child) => _TopIcon(
                  icon: Icons.apartment_rounded,
                  accent: scope != null,
                  tooltip: 'Pertubuhan: ${scope?.label ?? 'Semua Pertubuhan'}',
                  active: controller.isOpen,
                  onTap: () => _toggle(controller),
                ),
              )
            else
              MenuAnchor(
                controller: _scopeCtrl,
                alignmentOffset: const Offset(0, 10),
                style: _menuStyle(),
                menuChildren: [_scopeMenu()],
                builder: (context, controller, child) =>
                    _scopeChip(controller, scope),
              ),
            SizedBox(width: widget.mobile ? 4 : 10),
          ],
          MenuAnchor(
            controller: _notiCtrl,
            alignmentOffset: const Offset(-272, 8),
            style: _menuStyle(),
            menuChildren: [_notiMenu()],
            builder: (context, controller, child) => _TopIcon(
              icon: Icons.notifications_none_rounded,
              count: _notiUnread > 0 ? _notiUnread : null,
              dangerBadge: true,
              tooltip: 'Notifikasi',
              active: controller.isOpen,
              onTap: () => _toggle(controller),
            ),
          ),
          const SizedBox(width: 4),
          MenuAnchor(
            controller: _settingsCtrl,
            alignmentOffset: const Offset(-208, 8),
            style: _menuStyle(),
            menuChildren: [_settingsMenu()],
            builder: (context, controller, child) => _TopIcon(
              icon: Icons.tune_rounded,
              tooltip: 'Tetapan',
              active: controller.isOpen,
              onTap: () => _toggle(controller),
            ),
          ),
          if (!widget.mobile) ...[
            const SizedBox(width: 12),
            Container(width: 1, height: 26, color: AppColors.line),
            const SizedBox(width: 12),
          ] else
            const SizedBox(width: 6),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => _go(AppPage.profil),
              child: Row(
                children: [
                  MemberAvatar(
                    name: name,
                    size: 36,
                    photoUrl: facePhotoUrl(
                      user?.id ?? 0,
                      user?.faceRegisteredAt,
                    ),
                  ),
                  if (!widget.mobile) ...[
                    const SizedBox(width: 10),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: T.label.copyWith(
                            fontSize: 12,
                            color: AppColors.ink,
                          ),
                        ),
                        Text(
                          role,
                          style: T.bodySm.copyWith(
                            fontSize: 10,
                            color: AppColors.faint,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.keyboard_arrow_right_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _scopeChip(MenuController controller, PertubuhanScope? scope) {
    final selected = scope != null;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => _toggle(controller),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          constraints: const BoxConstraints(maxWidth: 320),
          decoration: BoxDecoration(
            color: controller.isOpen || selected
                ? AppColors.brandTint
                : AppColors.bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected
                  ? AppColors.brand.withValues(alpha: 0.45)
                  : AppColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.apartment_rounded,
                size: 20,
                color: selected ? AppColors.brandDeep : AppColors.muted,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      scope?.label ?? 'Semua Pertubuhan',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.label.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? AppColors.brandDeep : AppColors.ink,
                      ),
                    ),
                    if (selected && scope.typeName.isNotEmpty)
                      Text(
                        scope.typeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.micro.copyWith(
                          fontSize: 9.5,
                          color: AppColors.faint,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.expand_more_rounded,
                size: 20,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _scopeMenu() {
    final selectedId = AppSession.instance.scopeId;
    final query = _scopeQuery.trim().toLowerCase();
    final options = query.isEmpty
        ? _scopes
        : [
            for (final s in _scopes)
              if (s.name.toLowerCase().contains(query) ||
                  s.label.toLowerCase().contains(query) ||
                  s.typeName.toLowerCase().contains(query))
                s,
          ];
    return Container(
      width: widget.mobile ? 260 : 340,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'PILIH PERTUBUHAN',
                    style: T.micro.copyWith(color: AppColors.ink),
                  ),
                ),
                Text(
                  '${_scopes.length}',
                  style: T.label.copyWith(fontSize: 9, color: AppColors.faint),
                ),
              ],
            ),
          ),
          if (_scopes.length > 6)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextField(
                onChanged: (value) => setState(() => _scopeQuery = value),
                style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.ink),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Cari pertubuhan...',
                  hintStyle: T.bodySm.copyWith(
                    fontSize: 11,
                    color: AppColors.faint,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    size: 16,
                    color: AppColors.faint,
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 34),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  filled: true,
                  fillColor: AppColors.bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(color: AppColors.line),
                  ),
                ),
              ),
            ),
          Builder(
            builder: (context) {
              final showSemua = !_hideSemua;
              final rowCount = (showSemua ? 1 : 0) +
                  (options.isEmpty ? 1 : options.length);
              final listHeight = (rowCount * 54.0 + 8.0)
                  .clamp(54.0, 320.0)
                  .toDouble();
              return SizedBox(
                height: listHeight,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: rowCount,
                  itemBuilder: (context, index) {
                    if (showSemua && index == 0) {
                      return _scopeRow(null, selectedId);
                    }
                    if (options.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 14,
                        ),
                        child: Text(
                          'Tiada pertubuhan sepadan.',
                          style: T.bodySm.copyWith(
                            fontSize: 11,
                            color: AppColors.faint,
                          ),
                        ),
                      );
                    }
                    final option = options[index - (showSemua ? 1 : 0)];
                    return _scopeRow(option, selectedId);
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _scopeRow(PertubuhanScope? option, int selectedId) {
    final selected = option == null ? selectedId == 0 : option.id == selectedId;
    final label = option?.label ?? 'Semua Pertubuhan';
    final sub = option == null
        ? 'Tunjuk maklumat semua pertubuhan'
        : [option.typeName, option.name].where((s) => s.isNotEmpty).join(' · ');
    return InkWell(
      onTap: () => _applyScope(option),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandTint : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected
                ? AppColors.brand.withValues(alpha: 0.35)
                : AppColors.line,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: selected ? Colors.white : AppColors.bg,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                option == null ? Icons.public_rounded : Icons.apartment_rounded,
                size: 16,
                color: selected ? AppColors.brandDeep : AppColors.muted,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: selected ? AppColors.brandDeep : AppColors.ink,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if (sub.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.bodySm.copyWith(
                        fontSize: 9.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (selected)
              const Icon(
                Icons.check_rounded,
                size: 16,
                color: AppColors.brandDeep,
              ),
          ],
        ),
      ),
    );
  }

  Widget _notiMenu() {
    final unread = _notiUnread;
    return Container(
      width: 330,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'NOTIFIKASI',
                    style: T.micro.copyWith(color: AppColors.ink),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: unread > 0 ? AppColors.dangerSoft : AppColors.bg,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    unread > 0 ? '$unread BAHARU' : 'SEMUA DIBACA',
                    style: T.label.copyWith(
                      fontSize: 8.5,
                      color: unread > 0 ? AppColors.danger : AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_notiLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.2),
                ),
              ),
            )
          else if (_noti.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              child: Text(
                'Tiada notifikasi untuk anda.',
                style: T.bodySm.copyWith(fontSize: 11, color: AppColors.faint),
              ),
            )
          else
            for (final n in _noti.take(3)) _notiRow(n),
          const Divider(height: 18),
          InkWell(
            onTap: () => _go(AppPage.notifikasi),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
              child: Row(
                children: [
                  Text(
                    'Lihat semua notifikasi',
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: AppColors.brandDeep,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: AppColors.brandDeep,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notiRow(NotiInfo n) {
    final (icon, tint, color) = switch (n.type) {
      'SYSTEM' => (Icons.memory_rounded, AppColors.infoSoft, AppColors.info),
      'TINDAKAN' => (
        Icons.task_alt_rounded,
        AppColors.warningSoft,
        AppColors.warning,
      ),
      'PENA PIMPINAN' => (
        Icons.edit_note_rounded,
        AppColors.violetSoft,
        AppColors.violet,
      ),
      _ => (Icons.campaign_rounded, AppColors.brandTint, AppColors.brand),
    };
    return InkWell(
      onTap: () => _openNoti(n),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          n.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(
                            fontSize: 11.5,
                            color: AppColors.ink,
                            fontWeight: n.read
                                ? FontWeight.w600
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!n.read) ...[
                        const SizedBox(width: 6),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${notiTypeLabel(n.type)} · ${n.dateLabel}',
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
      ),
    );
  }

  Widget _settingsMenu() {
    final isAdmin = AppSession.instance.user?.type == 'ADMIN';
    final items = [
      (Icons.apartment_rounded, 'Organisasi', AppPage.organisasi),
      (Icons.manage_accounts_rounded, 'Pengguna', AppPage.pengguna),
      if (isAdmin)
        (Icons.admin_panel_settings_rounded, 'Tetapan Sistem', AppPage.sistem),
    ];
    return Container(
      width: 230,
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
            child: Text(
              'TETAPAN',
              style: T.micro.copyWith(color: AppColors.ink),
            ),
          ),
          for (final item in items)
            InkWell(
              onTap: () => _go(item.$3),
              borderRadius: BorderRadius.circular(9),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Icon(item.$1, size: 17, color: AppColors.muted),
                    const SizedBox(width: 10),
                    Text(
                      item.$2,
                      style: T.label.copyWith(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TopIcon extends StatefulWidget {
  const _TopIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.count,
    this.dangerBadge = false,
    this.active = false,
    this.accent = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final int? count;
  final bool dangerBadge;
  final bool active;
  final bool accent;

  @override
  State<_TopIcon> createState() => _TopIconState();
}

class _TopIconState extends State<_TopIcon> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: widget.active || _hover
                  ? AppColors.bg
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Center(
                  child: Icon(widget.icon, size: 20, color: AppColors.inkSoft),
                ),
                if (widget.count != null)
                  Positioned(
                    top: 7,
                    right: 7,
                    child: Container(
                      width: 15,
                      height: 15,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: widget.dangerBadge
                            ? AppColors.danger
                            : AppColors.brand,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: Text(
                        '${widget.count}',
                        style: const TextStyle(
                          fontFamily: T.font,
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileMenuButton extends StatelessWidget {
  const _MobileMenuButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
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
          Icons.menu_rounded,
          size: 20,
          color: AppColors.inkSoft,
        ),
      ),
    );
  }
}
