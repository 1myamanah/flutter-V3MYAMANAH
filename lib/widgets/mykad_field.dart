import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class MyKadField extends StatefulWidget {
  const MyKadField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.errorText,
    this.checking = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? errorText;
  final bool checking;

  @override
  State<MyKadField> createState() => _MyKadFieldState();
}

class _MyKadFieldState extends State<MyKadField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _focus.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focus.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  String get _digits => widget.controller.text.replaceAll(RegExp(r'\D'), '');

  @override
  Widget build(BuildContext context) {
    final digits = _digits;
    final hasError = widget.errorText != null;
    final activeIndex = digits.length >= 12 ? 11 : digits.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'No. MyKad',
              style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
            ),
            const Spacer(),
            Text(
              widget.checking ? 'Menyemak MyKad...' : '${digits.length}/12 digit',
              style: T.bodySm.copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: hasError
                    ? AppColors.danger
                    : widget.checking
                    ? AppColors.brandDeep
                    : AppColors.faint,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!_focus.hasFocus) _focus.requestFocus();
          },
          child: LayoutBuilder(
            builder: (context, c) {
              const gapTotal = 4 * 9 + 7 * 2;
              final boxWidth = (c.maxWidth - gapTotal) / 12;
              final fontSize = (boxWidth * 0.55).clamp(11.0, 16.0);
              final boxHeight = boxWidth < 26 ? 42.0 : 46.0;
              return Stack(
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < 12; i++) ...[
                        if (i > 0) SizedBox(width: (i == 6 || i == 8) ? 7 : 4),
                        Expanded(
                          child: _box(
                            i,
                            digits,
                            activeIndex,
                            hasError,
                            fontSize,
                            boxHeight,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Positioned.fill(
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focus,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(12),
                      ],
                      showCursor: false,
                      enableInteractiveSelection: false,
                      style: const TextStyle(
                        color: Colors.transparent,
                        height: 1,
                      ),
                      decoration: const InputDecoration(
                        isCollapsed: true,
                        filled: false,
                        fillColor: Colors.transparent,
                        hoverColor: Colors.transparent,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        counterText: '',
                      ),
                      onChanged: widget.onChanged,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.errorText!,
            style: T.bodySm.copyWith(fontSize: 11.5, color: AppColors.danger),
          ),
        ],
      ],
    );
  }

  Widget _box(
    int index,
    String digits,
    int activeIndex,
    bool hasError,
    double fontSize,
    double boxHeight,
  ) {
    final char = index < digits.length ? digits[index] : '';
    final active = _focus.hasFocus && index == activeIndex;
    final Border border;
    Color background;
    if (hasError) {
      border = Border.all(color: AppColors.danger, width: 1.4);
      background = AppColors.dangerSoft;
    } else if (active) {
      border = Border.all(color: AppColors.brand, width: 1.6);
      background = AppColors.brandTint;
    } else {
      border = Border.all(
        color: char.isEmpty
            ? AppColors.line
            : AppColors.faint.withValues(alpha: 0.55),
      );
      background = AppColors.surface;
    }
    return Container(
      height: boxHeight,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(9),
        border: border,
      ),
      child: Text(
        char,
        style: T.body.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
        ),
      ),
    );
  }
}
