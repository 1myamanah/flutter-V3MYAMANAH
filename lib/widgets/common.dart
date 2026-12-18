import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/phone.dart';

class Breakpoints {
  static bool mobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 760;
  static bool tablet(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 1100;
}

// ---------------------------------------------------------------------------
// Page + cards
// ---------------------------------------------------------------------------

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.badge,
  });

  final String eyebrow;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(eyebrow.toUpperCase(), style: T.micro),
        const SizedBox(height: 9),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(child: Text(title, style: T.h1.copyWith(fontSize: 24))),
            if (badge != null) ...[const SizedBox(width: 10), badge!],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 7),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Text(subtitle!, style: T.bodySm.copyWith(fontSize: 13)),
          ),
        ],
      ],
    );

    if (actions.isEmpty) return texts;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              texts,
              const SizedBox(height: 16),
              Wrap(spacing: 10, runSpacing: 10, children: actions),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: texts),
            const SizedBox(width: 16),
            Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        );
      },
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    this.title,
    this.trailing,
    this.header,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.fill = AppColors.surface,
    this.radius = AppRadius.card,
  });

  final String? title;
  final Widget? trailing;
  final Widget? header;
  final Widget child;
  final EdgeInsets padding;
  final Color fill;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[
            header!,
            const SizedBox(height: 18),
          ] else if (title != null) ...[
            Row(
              children: [
                Expanded(child: Text(title!.toUpperCase(), style: T.micro)),
                ?trailing,
              ],
            ),
            const SizedBox(height: 18),
          ],
          child,
        ],
      ),
    );
  }
}

class ResponsiveSplit extends StatelessWidget {
  const ResponsiveSplit({
    super.key,
    required this.first,
    required this.second,
    this.breakpoint = 980,
    this.firstFlex = 3,
    this.secondFlex = 2,
    this.gap = 20,
  });

  final Widget first;
  final Widget second;
  final double breakpoint;
  final int firstFlex;
  final int secondFlex;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < breakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              first,
              SizedBox(height: gap),
              second,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: firstFlex, child: first),
            SizedBox(width: gap),
            Expanded(flex: secondFlex, child: second),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Buttons
// ---------------------------------------------------------------------------

class PrimaryButton extends StatefulWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.expand = false,
    this.busy = false,
    this.small = false,
    this.color = AppColors.brand,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool expand;
  final bool busy;
  final bool small;
  final Color color;

  @override
  State<PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<PrimaryButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final height = widget.small ? 38.0 : 46.0;
    final disabled = widget.onTap == null && !widget.busy;
    final bg = disabled
        ? widget.color.withValues(alpha: 0.38)
        : widget.color == AppColors.brand
        ? (_hover ? AppColors.brandDeep : AppColors.brand)
        : (widget.color == AppColors.ink && _hover
              ? AppColors.inkSoft
              : widget.color);

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) {
        if (!disabled) setState(() => _hover = true);
      },
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: height,
        width: widget.expand ? double.infinity : null,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(AppRadius.button),
          boxShadow: !disabled && _hover ? AppShadows.brand : const [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: widget.busy ? null : widget.onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.small ? 14 : 18),
              child: Row(
                mainAxisSize: widget.expand
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.busy)
                    const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else if (widget.icon != null)
                    Icon(
                      widget.icon,
                      size: widget.small ? 16 : 17,
                      color: Colors.white,
                    ),
                  if (widget.busy || widget.icon != null)
                    const SizedBox(width: 8),
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontFamily: T.font,
                      fontSize: widget.small ? 12 : 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GhostButton extends StatefulWidget {
  const GhostButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.small = false,
    this.expand = false,
    this.danger = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool small;
  final bool expand;
  final bool danger;

  @override
  State<GhostButton> createState() => _GhostButtonState();
}

class _GhostButtonState extends State<GhostButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.danger ? AppColors.danger : AppColors.inkSoft;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: widget.small ? 38 : 46,
        width: widget.expand ? double.infinity : null,
        decoration: BoxDecoration(
          color: _hover ? const Color(0xFFF9FAFC) : Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.button),
          border: Border.all(
            color: widget.danger
                ? AppColors.danger.withValues(alpha: 0.35)
                : AppColors.line,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.button),
            onTap: widget.onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.small ? 13 : 16),
              child: Row(
                mainAxisSize: widget.expand
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: widget.small ? 15 : 17, color: fg),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    widget.label,
                    style: TextStyle(
                      fontFamily: T.font,
                      fontSize: widget.small ? 12 : 13,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LinkText extends StatelessWidget {
  const LinkText({
    super.key,
    required this.label,
    this.onTap,
    this.color = AppColors.brand,
    this.underline = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Color color;
  final bool underline;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Text(
          label,
          style: T.label.copyWith(
            fontSize: 12,
            color: color,
            fontWeight: FontWeight.w700,
            decoration: underline ? TextDecoration.underline : null,
            decorationColor: color,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inputs
// ---------------------------------------------------------------------------

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.obscure = false,
    this.suffix,
    this.prefixIcon,
    this.keyboardType,
    this.maxLines = 1,
    this.validator,
    this.onChanged,
    this.onFieldSubmitted,
    this.textInputAction,
    this.focusNode,
    this.autofocus = false,
    this.enabled = true,
    this.autofillHints,
    this.prefix,
    this.errorText,
    this.inputFormatters,
    this.labelTrailing,
    this.fontSize = 13,
    this.labelFontSize = 12,
  });

  final String? label;
  final Widget? labelTrailing;
  final String? hint;
  final TextEditingController? controller;
  final bool obscure;
  final Widget? suffix;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputAction? textInputAction;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool enabled;
  final Iterable<String>? autofillHints;
  final Widget? prefix;
  final String? errorText;
  final List<TextInputFormatter>? inputFormatters;
  final double fontSize;
  final double labelFontSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  label!,
                  style: T.label.copyWith(
                    fontSize: labelFontSize,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
              ?labelTrailing,
            ],
          ),
          const SizedBox(height: 8),
        ],
        TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          maxLines: obscure ? 1 : maxLines,
          validator: validator,
          onChanged: onChanged,
          onFieldSubmitted: onFieldSubmitted,
          textInputAction: textInputAction,
          focusNode: focusNode,
          autofocus: autofocus,
          enabled: enabled,
          autofillHints: autofillHints,
          inputFormatters: inputFormatters,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          style: T.body.copyWith(fontSize: fontSize, color: AppColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: T.bodySm.copyWith(
              fontSize: fontSize - 0.5,
              color: AppColors.faint,
            ),
            prefixIcon:
                prefix ??
                (prefixIcon == null
                    ? null
                    : Icon(prefixIcon, size: 18, color: AppColors.faint)),
            prefixIconConstraints: const BoxConstraints(
              minWidth: 46,
              minHeight: 40,
            ),
            suffixIcon: suffix,
            suffixIconConstraints: const BoxConstraints(
              minWidth: 44,
              minHeight: 40,
            ),
            errorText: errorText,
          ),
        ),
      ],
    );
  }
}

class PickerOption {
  const PickerOption({
    required this.value,
    required this.label,
    this.detail,
    this.badge,
  });

  final String value;
  final String label;
  final String? detail;
  final String? badge;
}

class SearchPickerField extends StatelessWidget {
  const SearchPickerField({
    super.key,
    this.label,
    required this.hint,
    required this.options,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.errorText,
    this.searchHint = 'Cari...',
  });

  final String? label;
  final String hint;
  final List<PickerOption> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool enabled;
  final String? errorText;
  final String searchHint;

  PickerOption? get _selected {
    for (final option in options) {
      if (option.value == value) return option;
    }
    return null;
  }

  Future<void> _open(BuildContext context) async {
    if (!enabled) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _PickerDialog(
        title: label ?? hint,
        searchHint: searchHint,
        options: options,
        selected: value,
      ),
    );
    if (selected == null || !context.mounted) return;
    onChanged(selected);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 8),
        ],
        InkWell(
          onTap: enabled ? () => _open(context) : null,
          borderRadius: BorderRadius.circular(AppRadius.field),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: enabled ? Colors.white : AppColors.bg,
              borderRadius: BorderRadius.circular(AppRadius.field),
              border: Border.all(
                color: errorText != null ? AppColors.danger : AppColors.line,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selected?.label ?? hint,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body.copyWith(
                      fontSize: 13,
                      color: selected == null ? AppColors.faint : AppColors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: enabled ? AppColors.muted : AppColors.faint,
                ),
              ],
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _PickerDialog extends StatefulWidget {
  const _PickerDialog({
    required this.title,
    required this.searchHint,
    required this.options,
    required this.selected,
  });

  final String title;
  final String searchHint;
  final List<PickerOption> options;
  final String? selected;

  @override
  State<_PickerDialog> createState() => _PickerDialogState();
}

class _PickerDialogState extends State<_PickerDialog> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<PickerOption> get _filtered {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return widget.options;
    return [
      for (final option in widget.options)
        if (option.label.toLowerCase().contains(query) ||
            (option.detail ?? '').toLowerCase().contains(query) ||
            (option.badge ?? '').toLowerCase().contains(query))
          option,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: maxHeight.clamp(320.0, 560.0).toDouble(),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: T.h3.copyWith(fontSize: 16),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.muted,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: TextField(
                controller: _search,
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                style: T.body.copyWith(fontSize: 13, color: AppColors.ink),
                decoration: InputDecoration(
                  hintText: widget.searchHint,
                  prefixIcon: const Icon(Icons.search_rounded, size: 18),
                  isDense: true,
                ),
              ),
            ),
            const Divider(height: 1, color: AppColors.line),
            Flexible(
              child: _filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(
                        'Tiada pilihan sepadan.',
                        textAlign: TextAlign.center,
                        style: T.bodySm.copyWith(
                          fontSize: 12,
                          color: AppColors.muted,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: _filtered.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: AppColors.line),
                      itemBuilder: (context, index) {
                        final option = _filtered[index];
                        final active = option.value == widget.selected;
                        return InkWell(
                          onTap: () => Navigator.of(context).pop(option.value),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        option.label,
                                        style: T.label.copyWith(
                                          fontSize: 12.5,
                                          color: AppColors.ink,
                                          fontWeight: active
                                              ? FontWeight.w700
                                              : FontWeight.w600,
                                        ),
                                      ),
                                      if (option.detail != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          option.detail!,
                                          style: T.bodySm.copyWith(
                                            fontSize: 10.5,
                                            color: AppColors.faint,
                                          ),
                                        ),
                                      ],
                                      if (option.badge != null) ...[
                                        const SizedBox(height: 5),
                                        StatusChip(
                                          label: option.badge!,
                                          tone: StatusTone.neutral,
                                          showDot: false,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (active)
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    size: 18,
                                    color: AppColors.brand,
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  const SearchBox({
    super.key,
    this.hint = 'Cari...',
    this.controller,
    this.onChanged,
    this.onTap,
    this.readOnly = false,
    this.width,
    this.trailing,
    this.autofocus = false,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool readOnly;
  final double? width;
  final Widget? trailing;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const SizedBox(width: 13),
          const Icon(Icons.search_rounded, size: 19, color: AppColors.faint),
          const SizedBox(width: 9),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onTap: onTap,
              readOnly: readOnly,
              autofocus: autofocus,
              style: T.body.copyWith(fontSize: 12.5, color: AppColors.ink),
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: hint,
                hintStyle: T.bodySm.copyWith(
                  fontSize: 12.5,
                  color: AppColors.faint,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (trailing != null) trailing! else const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class FilterPills extends StatelessWidget {
  const FilterPills({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.counts,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  final Map<String, int>? counts;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final active = option == selected;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => onSelected(option),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: active ? AppColors.ink : Colors.white,
                borderRadius: BorderRadius.circular(99),
                border: Border.all(
                  color: active ? AppColors.ink : AppColors.line,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    option,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: active ? Colors.white : AppColors.muted,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                  if (counts != null && counts!.containsKey(option)) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? Colors.white.withValues(alpha: 0.2)
                            : AppColors.bg,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${counts![option]}',
                        style: T.label.copyWith(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: active ? Colors.white : AppColors.inkSoft,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class AppDropdown extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.width,
    this.icon,
  });

  final String value;
  final List<String> items;
  final ValueChanged<String?> onChanged;
  final double? width;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final expanded = width != null;
    final dropdown = DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isDense: true,
        isExpanded: expanded,
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          size: 18,
          color: AppColors.muted,
        ),
        style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        borderRadius: BorderRadius.circular(14),
        dropdownColor: Colors.white,
        onChanged: onChanged,
        items: items
            .map(
              (e) => DropdownMenuItem(
                value: e,
                child: Text(
                  e,
                  style: T.label.copyWith(
                    fontSize: 12,
                    color: AppColors.inkSoft,
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
    return Container(
      width: width,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: AppColors.faint),
            const SizedBox(width: 8),
          ],
          if (expanded) Expanded(child: dropdown) else dropdown,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Chips, avatars, indicators
// ---------------------------------------------------------------------------

enum StatusTone { success, warning, danger, info, neutral, brand, violet }

StatusTone toneFor(String value) {
  switch (value) {
    case 'Aktif':
    case 'Dibayar':
    case 'Masuk':
    case 'Selesai':
      return StatusTone.success;
    case 'Baru':
    case 'Baharu':
    case 'Akan Datang':
      return StatusTone.info;
    case 'Tertunggak':
    case 'Keluar':
    case 'Tinggi':
    case 'Mendesak':
      return StatusTone.danger;
    case 'Sebahagian':
    case 'Dalam Tindakan':
    case 'Menunggu':
    case 'Sederhana':
    case 'Pendaftaran Dibuka':
      return StatusTone.warning;
    case 'Tidak Aktif':
    case 'Rendah':
      return StatusTone.neutral;
    default:
      return StatusTone.neutral;
  }
}

StatusTone aduanTypeTone(String type) {
  switch (type) {
    case 'Terbuka':
      return StatusTone.info;
    case 'Sistem':
      return StatusTone.violet;
    case 'Disiplin':
      return StatusTone.warning;
    case 'Organisasi':
      return StatusTone.brand;
    case 'Kemudahan':
      return StatusTone.info;
    case 'Kebajikan':
      return StatusTone.success;
    case 'Yuran':
      return StatusTone.warning;
    case 'Aktiviti':
      return StatusTone.brand;
    default:
      return StatusTone.neutral;
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone,
    this.showDot = true,
    this.blinkDot = false,
    this.fontSize,
  });

  final String label;
  final StatusTone? tone;
  final bool showDot;
  final bool blinkDot;
  final double? fontSize;

  static const _map = {
    StatusTone.success: (AppColors.success, AppColors.successSoft),
    StatusTone.warning: (AppColors.warning, AppColors.warningSoft),
    StatusTone.danger: (AppColors.danger, AppColors.dangerSoft),
    StatusTone.info: (AppColors.info, AppColors.infoSoft),
    StatusTone.neutral: (AppColors.muted, Color(0xFFF2F4F7)),
    StatusTone.brand: (AppColors.brandDeep, AppColors.brandSoft),
    StatusTone.violet: (AppColors.violet, AppColors.violetSoft),
  };

  @override
  Widget build(BuildContext context) {
    final t = tone ?? toneFor(label);
    final colors = _map[t]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: colors.$2,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            if (blinkDot)
              _BlinkDot(color: colors.$1)
            else
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: colors.$1,
                  shape: BoxShape.circle,
                ),
              ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: T.font,
              fontSize: fontSize ?? 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: colors.$1,
            ),
          ),
        ],
      ),
    );
  }
}

class _BlinkDot extends StatefulWidget {
  const _BlinkDot({required this.color});

  final Color color;

  @override
  State<_BlinkDot> createState() => _BlinkDotState();
}

class _BlinkDotState extends State<_BlinkDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(
        begin: 1,
        end: 0.2,
      ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
      child: Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      ),
    );
  }
}

class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({
    super.key,
    required this.name,
    this.size = 38,
    this.square = false,
  });

  final String name;
  final double size;
  final bool square;

  static const _palette = [
    (Color(0xFFFFF3E2), Color(0xFFB25E09)),
    (Color(0xFFEAF4FF), Color(0xFF175CD3)),
    (Color(0xFFE6F7F0), Color(0xFF067647)),
    (Color(0xFFF2EEFF), Color(0xFF5B3FD6)),
    (Color(0xFFFDF2FA), Color(0xFFA3227C)),
  ];

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where(
          (p) =>
              !p.toLowerCase().startsWith('bin') &&
              !p.toLowerCase().startsWith('binti') &&
              !p.toLowerCase().startsWith('a/l'),
        )
        .toList();
    if (parts.isEmpty) return 'M';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1))
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final colors =
        _palette[name.codeUnits.fold<int>(0, (a, b) => a + b) %
            _palette.length];
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.$1,
        borderRadius: BorderRadius.circular(square ? size * 0.3 : 99),
      ),
      alignment: Alignment.center,
      child: Text(
        _initials,
        style: TextStyle(
          fontFamily: T.font,
          fontSize: size * 0.34,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: colors.$2,
        ),
      ),
    );
  }
}

class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
    required this.value,
    this.color = AppColors.brand,
    this.height = 6,
  });

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0).toDouble(),
        minHeight: height,
        backgroundColor: AppColors.line,
        color: color,
      ),
    );
  }
}

class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.text,
    this.icon = Icons.info_outline_rounded,
    this.tone = StatusTone.brand,
    this.action,
  });

  final String text;
  final IconData icon;
  final StatusTone tone;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = StatusChip._map[tone]!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: colors.$2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: colors.$1),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: T.bodySm.copyWith(
                fontSize: 11.5,
                color: colors.$1.withValues(alpha: 0.95),
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Tables
// ---------------------------------------------------------------------------

class TableCol {
  const TableCol(
    this.label, {
    this.flex = 2,
    this.align = TextAlign.left,
    this.width,
  });

  final String label;
  final int flex;
  final TextAlign align;
  final double? width;
}

class SimpleTable extends StatelessWidget {
  const SimpleTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onRowTap,
    this.minWidth = 680,
    this.rowPadding = const EdgeInsets.symmetric(vertical: 12),
  });

  final List<TableCol> columns;
  final List<List<Widget>> rows;
  final void Function(int index)? onRowTap;
  final double minWidth;
  final EdgeInsets rowPadding;

  Alignment _alignment(TextAlign a) {
    switch (a) {
      case TextAlign.right:
        return Alignment.centerRight;
      case TextAlign.center:
        return Alignment.center;
      default:
        return Alignment.centerLeft;
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(constraints.maxWidth, minWidth);
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: columns
                        .map(
                          (c) => Expanded(
                            flex: c.flex,
                            child: Align(
                              alignment: _alignment(c.align),
                              child: Text(
                                c.label.toUpperCase(),
                                style: T.micro.copyWith(fontSize: 9.5),
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
                const Divider(height: 1),
                ...List.generate(rows.length, (i) {
                  final row = Container(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: i == rows.length - 1
                              ? Colors.transparent
                              : AppColors.line,
                        ),
                      ),
                    ),
                    padding: rowPadding,
                    child: Row(
                      children: List.generate(columns.length, (j) {
                        final c = columns[j];
                        return Expanded(
                          flex: c.flex,
                          child: Align(
                            alignment: _alignment(c.align),
                            child: rows[i][j],
                          ),
                        );
                      }),
                    ),
                  );
                  if (onRowTap == null) return row;
                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => onRowTap!(i),
                      hoverColor: AppColors.bg,
                      child: row,
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}

class PaginationBar extends StatelessWidget {
  const PaginationBar({
    super.key,
    required this.from,
    required this.to,
    required this.total,
    this.pages = 3,
  });

  final int from;
  final int to;
  final int total;
  final int pages;

  @override
  Widget build(BuildContext context) {
    Widget pageButton(String label, bool active) {
      return Container(
        width: 30,
        height: 30,
        margin: const EdgeInsets.only(left: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? AppColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? AppColors.ink : AppColors.line),
        ),
        child: Text(
          label,
          style: T.label.copyWith(
            fontSize: 11,
            color: active ? Colors.white : AppColors.muted,
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: Text(
            'Menunjukkan $from–$to daripada $total',
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
          ),
        ),
        for (var i = 1; i <= pages; i++) pageButton('$i', i == 1),
        const SizedBox(width: 2),
        Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.only(left: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppColors.line),
          ),
          child: const Icon(
            Icons.chevron_right_rounded,
            size: 16,
            color: AppColors.muted,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Charts (painted, no external packages)
// ---------------------------------------------------------------------------

class AreaChart extends StatelessWidget {
  const AreaChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 210,
    this.color = AppColors.brand,
  });

  final List<double> values;
  final List<String> labels;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _AreaChartPainter(
          values: values,
          labels: labels,
          color: color,
        ),
      ),
    );
  }
}

class _AreaChartPainter extends CustomPainter {
  _AreaChartPainter({
    required this.values,
    required this.labels,
    required this.color,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const bottom = 20.0;
    const top = 10.0;
    final chartHeight = size.height - bottom - top;
    final maxValue = values.reduce(math.max) * 1.18;

    Offset point(int i) {
      final x = values.length == 1
          ? size.width / 2
          : i * (size.width / (values.length - 1));
      final y = top + chartHeight * (1 - values[i] / maxValue);
      return Offset(x, y);
    }

    final gridPaint = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = top + chartHeight * (i / 3);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final path = Path();
    final points = List.generate(values.length, point);
    path.moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final midX = (prev.dx + curr.dx) / 2;
      path.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(points.last.dx, size.height - bottom)
      ..lineTo(points.first.dx, size.height - bottom)
      ..close();

    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.20), color.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fill);

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    canvas.drawPath(path, line);

    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      canvas.drawCircle(p, 3.8, Paint()..color = Colors.white);
      canvas.drawCircle(
        p,
        3.8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = color,
      );
    }

    final last = points.last;
    canvas.drawCircle(
      last,
      5.2,
      Paint()..color = color.withValues(alpha: 0.18),
    );

    for (var i = 0; i < labels.length && i < points.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: T.bodySm.copyWith(fontSize: 10, color: AppColors.faint),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      var x = points[i].dx - tp.width / 2;
      x = x.clamp(0.0, size.width - tp.width).toDouble();
      tp.paint(canvas, Offset(x, size.height - bottom + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _AreaChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.labels != labels;
}

class DonutSlice {
  const DonutSlice(this.value, this.color, this.label);

  final double value;
  final Color color;
  final String label;
}

class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.slices,
    this.size = 168,
    this.centerTitle,
    this.centerSub,
    this.strokeWidth = 16,
  });

  final List<DonutSlice> slices;
  final double size;
  final String? centerTitle;
  final String? centerSub;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(slices, strokeWidth),
          ),
          if (centerTitle != null)
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(centerTitle!, style: T.number.copyWith(fontSize: 25)),
                if (centerSub != null)
                  Text(
                    centerSub!,
                    style: T.bodySm.copyWith(
                      fontSize: 10.5,
                      color: AppColors.faint,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices, this.strokeWidth);

  final List<DonutSlice> slices;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final total = slices.fold<double>(0, (a, b) => a + b.value);
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: size.width / 2 - strokeWidth / 2 - 1,
    );
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = AppColors.line;
    canvas.drawArc(rect, 0, math.pi * 2, false, bg);

    var start = -math.pi / 2;
    for (final slice in slices) {
      final sweep = total == 0 ? 0.0 : (slice.value / total) * math.pi * 2;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = slice.color;
      final gap = sweep > 0.12 ? 0.06 : 0.0;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(sweep - gap, 0.0),
        false,
        paint,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}

class ChartSeries {
  const ChartSeries(this.values, this.color);

  final List<double> values;
  final Color color;
}

class BarsChart extends StatelessWidget {
  const BarsChart({
    super.key,
    required this.labels,
    required this.series,
    this.height = 190,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BarsPainter(labels: labels, series: series),
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({required this.labels, required this.series});

  final List<String> labels;
  final List<ChartSeries> series;

  @override
  void paint(Canvas canvas, Size size) {
    if (labels.isEmpty || series.isEmpty) return;
    const bottom = 20.0;
    const top = 8.0;
    final chartHeight = size.height - bottom - top;
    final all = series.expand((s) => s.values);
    final peak = all.reduce(math.max);
    final maxValue = peak <= 0 ? 1.0 : peak * 1.15;
    final groupWidth = size.width / labels.length;
    final barWidth = math.min(14.0, groupWidth / (series.length + 1.4));
    final gap = 4.0;

    for (var i = 0; i < labels.length; i++) {
      final groupCenter = groupWidth * i + groupWidth / 2;
      final totalWidth = series.length * barWidth + (series.length - 1) * gap;
      var x = groupCenter - totalWidth / 2;
      for (final s in series) {
        final value = i < s.values.length ? s.values[i] : 0;
        final h = chartHeight * (value / maxValue);
        final barTop = top + chartHeight - h;
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(x, barTop, barWidth, h),
          const Radius.circular(4),
        );
        canvas.drawRRect(rect, Paint()..color = s.color);
        final text = value == value.roundToDouble()
            ? value.round().toString()
            : value.toStringAsFixed(1);
        final vp = TextPainter(
          text: TextSpan(
            text: text,
            style: T.bodySm.copyWith(
              fontSize: 8.5,
              height: 1,
              fontWeight: FontWeight.w700,
              color: AppColors.inkSoft,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final labelX = (x + barWidth / 2 - vp.width / 2)
            .clamp(0.0, math.max(0.0, size.width - vp.width))
            .toDouble();
        vp.paint(
          canvas,
          Offset(labelX, math.max(0.0, barTop - vp.height - 2)),
        );
        x += barWidth + gap;
      }
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: T.bodySm.copyWith(fontSize: 10, color: AppColors.faint),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(groupCenter - tp.width / 2, size.height - bottom + 6),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter oldDelegate) => true;
}

class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.color = AppColors.brand,
    this.width = 62,
    this.height = 26,
  });

  final List<double> values;
  final Color color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(painter: _SparkPainter(values, color)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final min = values.reduce(math.min);
    final max = values.reduce(math.max);
    final range = max - min == 0 ? 1 : max - min;
    final points = List.generate(values.length, (i) {
      final x = i * size.width / (values.length - 1);
      final y = size.height - 3 - (values[i] - min) / range * (size.height - 6);
      return Offset(x, y);
    });
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) => true;
}

// ---------------------------------------------------------------------------
// Stat tile
// ---------------------------------------------------------------------------

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.delta,
    this.positive = true,
    this.icon,
    this.tint = AppColors.brandSoft,
    this.iconColor = AppColors.brandDeep,
    this.spark,
  });

  final String label;
  final String value;
  final String? caption;
  final String? delta;
  final bool positive;
  final IconData? icon;
  final Color tint;
  final Color iconColor;
  final List<double>? spark;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 150,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 19, color: iconColor),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: T.label.copyWith(
                    fontSize: 11,
                    color: AppColors.muted,
                    height: 1.35,
                  ),
                ),
              ),
              if (spark != null) Sparkline(values: spark!, color: iconColor),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.number,
                ),
              ),
              if (delta != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: positive
                        ? AppColors.successSoft
                        : AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        positive
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        size: 10,
                        color: positive ? AppColors.success : AppColors.danger,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        delta!,
                        style: T.label.copyWith(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: positive
                              ? AppColors.success
                              : AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (caption != null) ...[
            const SizedBox(height: 4),
            Text(
              caption!,
              style: T.bodySm.copyWith(fontSize: 10.5, color: AppColors.faint),
            ),
          ],
        ],
      ),
    );
  }
}

class MiniStat extends StatelessWidget {
  const MiniStat({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.caption,
    this.tint = AppColors.brandSoft,
    this.iconColor = AppColors.brandDeep,
    this.valueColor,
    this.onTap,
  });

  final String label;
  final String value;
  final String? caption;
  final IconData icon;
  final Color tint;
  final Color iconColor;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: AppColors.line),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: T.micro.copyWith(
                        fontSize: 8.5,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.number.copyWith(fontSize: 16, color: valueColor),
                    ),
                    if (caption != null && caption!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Tooltip(
                        message: caption!,
                        child: Text(
                          caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.label.copyWith(
                            fontSize: 10,
                            height: 1.25,
                            fontWeight: FontWeight.w700,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class StatGrid extends StatelessWidget {
  const StatGrid({
    super.key,
    required this.children,
    this.gap = 16,
    this.columns,
  });

  final List<Widget> children;
  final double gap;

  /// Fixed column count. Avoids LayoutBuilder so the grid reports a real
  /// intrinsic height inside IntrinsicHeight rows.
  final int? columns;

  @override
  Widget build(BuildContext context) {
    final fixed = columns;
    if (fixed != null && fixed > 0) return _grid(fixed);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return _grid(width >= 1120 ? 4 : (width >= 640 ? 2 : 1));
      },
    );
  }

  Widget _grid(int cols) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += cols) {
      final chunk = children.sublist(i, math.min(i + cols, children.length));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var j = 0; j < cols; j++) ...[
                if (j > 0) SizedBox(width: gap),
                Expanded(child: j < chunk.length ? chunk[j] : const SizedBox()),
              ],
            ],
          ),
        ),
      );
      if (i + cols < children.length) rows.add(SizedBox(height: gap));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: rows,
    );
  }
}

// ---------------------------------------------------------------------------
// Detail helpers + dialogs
// ---------------------------------------------------------------------------

class KeyValue extends StatelessWidget {
  const KeyValue({
    super.key,
    required this.label,
    required this.value,
    this.valueStyle,
    this.trailing,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 150,
            child: Text(
              label,
              style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.faint),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style:
                  valueStyle ??
                  T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

void showAppSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      margin: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      content: Row(
        children: [
          Icon(
            error
                ? Icons.error_outline_rounded
                : Icons.check_circle_outline_rounded,
            size: 18,
            color: error ? const Color(0xFFFFB4AB) : const Color(0xFF8CE9C0),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: T.bodySm.copyWith(color: Colors.white, fontSize: 12.5),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<R?> showAppDialog<R>(
  BuildContext context, {
  required String title,
  String? subtitle,
  required Widget child,
  required List<Widget> actions,
  double width = 560,
  bool barrierDismissible = true,
}) {
  return showDialog<R>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: AppColors.ink.withValues(alpha: 0.45),
    builder: (ctx) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: width,
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: T.h2.copyWith(fontSize: 18)),
                        if (subtitle != null) ...[
                          const SizedBox(height: 5),
                          Text(
                            subtitle,
                            style: T.bodySm.copyWith(fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(ctx).pop(),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: AppColors.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              child,
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    actions[i],
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class PhoneTextField extends StatelessWidget {
  const PhoneTextField({
    super.key,
    required this.label,
    required this.controller,
    this.hint = '142060458',
    this.errorText,
    this.onChanged,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: label,
      hint: hint,
      controller: controller,
      prefix: SizedBox(
        width: 46,
        height: 46,
        child: Center(
          child: Text(
            '+60',
            style: T.body.copyWith(
              fontSize: 13,
              color: AppColors.inkSoft,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      keyboardType: TextInputType.phone,
      inputFormatters: [PhoneMaskFormatter()],
      errorText: errorText,
      onChanged: onChanged,
      enabled: enabled,
    );
  }
}

class UpperCaseTextFormatter extends TextInputFormatter {
  const UpperCaseTextFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final upper = newValue.text.toUpperCase();
    if (upper == newValue.text) return newValue;
    final selection = newValue.selection;
    return TextEditingValue(
      text: upper,
      selection:
          selection.isValid &&
              selection.start <= upper.length &&
              selection.end <= upper.length
          ? selection
          : TextSelection.collapsed(offset: upper.length),
    );
  }
}
