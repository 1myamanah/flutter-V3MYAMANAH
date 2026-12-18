import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../theme/app_theme.dart';
import 'common.dart';

const _weekdayLabels = ['Isn', 'Sel', 'Rab', 'Kha', 'Jum', 'Sab', 'Ahd'];
const _monthNames = [
  'Januari',
  'Februari',
  'Mac',
  'April',
  'Mei',
  'Jun',
  'Julai',
  'Ogos',
  'September',
  'Oktober',
  'November',
  'Disember',
];

String _two(int v) => v.toString().padLeft(2, '0');

String _isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';

class _PickerResult {
  const _PickerResult.set(DateTime this.date) : cleared = false;
  const _PickerResult.clear() : date = null, cleared = true;

  final DateTime? date;
  final bool cleared;
}

class _PopoverLayout extends SingleChildLayoutDelegate {
  _PopoverLayout(this.anchor);

  final Rect anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = anchor.left.clamp(8.0, size.width - childSize.width - 8.0);
    var top = anchor.bottom + 8;
    if (top + childSize.height > size.height - 8) {
      top = anchor.top - childSize.height - 8;
    }
    if (top < 8) top = 8;
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(_PopoverLayout oldDelegate) =>
      oldDelegate.anchor != anchor;
}

Future<_PickerResult?> _openPopover(
  BuildContext context, {
  required Rect anchor,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<_PickerResult>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup',
    barrierColor: const Color(0x14101828),
    transitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (context, _, _) => CustomSingleChildLayout(
      delegate: _PopoverLayout(anchor),
      child: builder(context),
    ),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
      child: child,
    ),
  );
}

/// In-app calendar popover anchored to the field.
class _CalendarCard extends StatefulWidget {
  const _CalendarCard({
    required this.initialDate,
    required this.initialTime,
    required this.withTime,
    required this.canClear,
    this.minDate,
    this.minDateTime,
  });

  final DateTime? initialDate;
  final DateTime? initialTime;
  final bool withTime;
  final bool canClear;
  final DateTime? minDate;
  final DateTime? minDateTime;

  @override
  State<_CalendarCard> createState() => _CalendarCardState();
}

class _CalendarCardState extends State<_CalendarCard> {
  late DateTime _month;
  late DateTime _selected;
  late int _hour12;
  late int _minute;
  late bool _pm;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final minDay = _minDay;
    final minMoment = _minMoment;
    final initial = widget.initialDate;
    DateTime date;
    DateTime time;
    if (initial != null &&
        (minMoment == null || !initial.isBefore(minMoment))) {
      date = initial;
      time = widget.initialTime ?? initial;
    } else if (minMoment != null) {
      date = minMoment;
      time = minMoment;
    } else {
      date =
          initial ?? (minDay != null && minDay.isAfter(today) ? minDay : now);
      time = widget.initialTime ?? now;
    }
    _selected = DateTime(date.year, date.month, date.day);
    _month = DateTime(date.year, date.month, 1);
    _hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    _minute = minMoment != null || widget.initialTime != null
        ? time.minute
        : (time.minute ~/ 5) * 5;
    _pm = time.hour >= 12;
  }

  DateTime? get _minDay {
    final min = widget.minDateTime ?? widget.minDate;
    if (min == null) return null;
    return DateTime(min.year, min.month, min.day);
  }

  DateTime? get _minMoment {
    final min = widget.minDateTime;
    if (min == null) return null;
    return DateTime(min.year, min.month, min.day, min.hour, min.minute);
  }

  bool _isDisabledDay(DateTime date) {
    final minDay = _minDay;
    if (minDay == null) return false;
    return DateTime(date.year, date.month, date.day).isBefore(minDay);
  }

  int get _hour24 => (_hour12 % 12) + (_pm ? 12 : 0);

  void _clampTimeToMin() {
    final min = _minMoment;
    if (min == null) return;
    final candidate = DateTime(
      _selected.year,
      _selected.month,
      _selected.day,
      _hour24,
      _minute,
    );
    if (!candidate.isBefore(min)) return;
    _hour12 = min.hour % 12 == 0 ? 12 : min.hour % 12;
    _pm = min.hour >= 12;
    _minute = min.minute;
  }

  void _selectDay(DateTime date) {
    if (_isDisabledDay(date)) return;
    if (widget.withTime) {
      setState(() {
        _selected = date;
        _clampTimeToMin();
      });
      return;
    }
    Navigator.of(context).pop(_PickerResult.set(date));
  }

  void _submit() {
    if (_isDisabledDay(_selected)) return;
    var value = DateTime(
      _selected.year,
      _selected.month,
      _selected.day,
      _hour24,
      _minute,
    );
    final min = _minMoment;
    if (min != null && value.isBefore(min)) value = min;
    Navigator.of(context).pop(_PickerResult.set(value));
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 318,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line),
          boxShadow: AppShadows.lifted,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(),
            const SizedBox(height: 10),
            _weekdays(),
            const SizedBox(height: 4),
            _grid(),
            if (widget.withTime) ...[
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.line),
              const SizedBox(height: 12),
              _timeRow(),
            ],
            const SizedBox(height: 12),
            _footer(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        _navButton(Icons.chevron_left_rounded, () {
          setState(() => _month = DateTime(_month.year, _month.month - 1, 1));
        }),
        Expanded(
          child: Text(
            '${_monthNames[_month.month - 1]} ${_month.year}',
            textAlign: TextAlign.center,
            style: T.h3.copyWith(fontSize: 13.5),
          ),
        ),
        _navButton(Icons.chevron_right_rounded, () {
          setState(() => _month = DateTime(_month.year, _month.month + 1, 1));
        }),
      ],
    );
  }

  Widget _navButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Icon(icon, size: 18, color: AppColors.inkSoft),
      ),
    );
  }

  Widget _weekdays() {
    return Row(
      children: [
        for (final label in _weekdayLabels)
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: T.label.copyWith(fontSize: 10, color: AppColors.faint),
            ),
          ),
      ],
    );
  }

  Widget _grid() {
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = DateTime(_month.year, _month.month, 1).weekday - 1;
    final total = ((leading + daysInMonth + 6) ~/ 7) * 7;
    final today = DateTime.now();
    final showSelected = widget.withTime || widget.initialDate != null;
    final rows = <Widget>[];
    for (var row = 0; row < total ~/ 7; row++) {
      final cells = <Widget>[];
      for (var col = 0; col < 7; col++) {
        final index = row * 7 + col;
        final day = index - leading + 1;
        if (day < 1 || day > daysInMonth) {
          cells.add(const SizedBox(height: 34));
          continue;
        }
        final date = DateTime(_month.year, _month.month, day);
        final selected = showSelected && DateUtils.isSameDay(date, _selected);
        final isToday = DateUtils.isSameDay(date, today);
        final disabled = _isDisabledDay(date);
        cells.add(
          GestureDetector(
            onTap: disabled ? null : () => _selectDay(date),
            child: Container(
              height: 34,
              alignment: Alignment.center,
              child: Container(
                width: 32,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.brand : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  border: !selected && isToday
                      ? Border.all(
                          color: AppColors.brand.withValues(alpha: 0.55),
                        )
                      : null,
                ),
                child: Text(
                  '$day',
                  style: T.label.copyWith(
                    fontSize: 12,
                    color: selected
                        ? Colors.white
                        : disabled
                        ? AppColors.faint.withValues(alpha: 0.5)
                        : AppColors.inkSoft,
                  ),
                ),
              ),
            ),
          ),
        );
      }
      rows.add(
        Row(children: [for (final cell in cells) Expanded(child: cell)]),
      );
    }
    return Column(children: rows);
  }

  Widget _timeRow() {
    return Row(
      children: [
        Text(
          'Masa',
          style: T.label.copyWith(fontSize: 11.5, color: AppColors.faint),
        ),
        const Spacer(),
        _stepper(
          '$_hour12',
          up: () => setState(() {
            _hour12 = _hour12 % 12 + 1;
            _clampTimeToMin();
          }),
          down: () => setState(() {
            _hour12 = _hour12 == 1 ? 12 : _hour12 - 1;
            _clampTimeToMin();
          }),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Text(
            ':',
            style: T.h3.copyWith(fontSize: 14, color: AppColors.inkSoft),
          ),
        ),
        _stepper(
          _two(_minute),
          up: () => setState(() {
            _minute = (_minute + 5) % 60;
            _clampTimeToMin();
          }),
          down: () => setState(() {
            _minute = (_minute + 55) % 60;
            _clampTimeToMin();
          }),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final pm in [false, true])
                GestureDetector(
                  onTap: () => setState(() {
                    _pm = pm;
                    _clampTimeToMin();
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _pm == pm ? AppColors.brand : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      pm ? 'PM' : 'AM',
                      style: T.label.copyWith(
                        fontSize: 10.5,
                        color: _pm == pm ? Colors.white : AppColors.inkSoft,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _stepper(
    String label, {
    required VoidCallback up,
    required VoidCallback down,
  }) {
    return Container(
      width: 54,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Center(
              child: Text(
                label,
                style: T.label.copyWith(fontSize: 13, color: AppColors.ink),
              ),
            ),
          ),
          SizedBox(
            width: 20,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: up,
                  child: const Icon(
                    Icons.keyboard_arrow_up_rounded,
                    size: 16,
                    color: AppColors.muted,
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: down,
                  child: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    final today = DateTime.now();
    final clearButton = GhostButton(
      label: 'Kosongkan',
      small: true,
      onTap: () => Navigator.of(context).pop(const _PickerResult.clear()),
    );
    if (!widget.withTime) {
      return Row(
        children: [
          if (widget.canClear) clearButton,
          const Spacer(),
          GhostButton(
            label: 'Hari ini',
            small: true,
            onTap: () => Navigator.of(context).pop(
              _PickerResult.set(DateTime(today.year, today.month, today.day)),
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        if (widget.canClear) clearButton,
        const Spacer(),
        GhostButton(
          label: 'Batal',
          small: true,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: _submit,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.brand,
              borderRadius: BorderRadius.circular(AppRadius.button),
            ),
            child: Text(
              'Pilih',
              style: T.label.copyWith(fontSize: 11.5, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}

/// Field showing a date (ISO yyyy-mm-dd in [value]) with an in-app calendar.
class DatePickerField extends StatefulWidget {
  const DatePickerField({
    super.key,
    this.label,
    required this.value,
    required this.onChanged,
    this.hint = 'Pilih tarikh',
    this.errorText,
    this.allowClear = true,
    this.width,
    this.enabled = true,
  });

  final String? label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String hint;
  final String? errorText;
  final bool allowClear;
  final double? width;
  final bool enabled;

  @override
  State<DatePickerField> createState() => _DatePickerFieldState();
}

class _DatePickerFieldState extends State<DatePickerField> {
  final _fieldKey = GlobalKey();

  Rect _anchorRect() {
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box?.localToGlobal(Offset.zero) ?? Offset.zero;
    final size = box?.size ?? const Size(260, 46);
    return origin & size;
  }

  Future<void> _open() async {
    if (!widget.enabled) return;
    final hasValue = widget.value != null && widget.value!.isNotEmpty;
    final anchor = _anchorRect();
    final result = await _openPopover(
      context,
      anchor: anchor,
      builder: (_) => _CalendarCard(
        initialDate: hasValue ? DateTime.tryParse(widget.value!) : null,
        initialTime: null,
        withTime: false,
        canClear: widget.allowClear && hasValue,
      ),
    );
    if (!mounted || result == null) return;
    if (result.cleared) {
      widget.onChanged(null);
    } else if (result.date != null) {
      widget.onChanged(_isoDate(result.date!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final hasValue = value != null && value.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          width: widget.width,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _open,
            child: Container(
              key: _fieldKey,
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: widget.enabled ? Colors.white : AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadius.field),
                border: Border.all(
                  color: widget.errorText != null
                      ? AppColors.danger
                      : AppColors.line,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hasValue ? formatApiDate(value) : widget.hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.body.copyWith(
                        fontSize: 13,
                        color: hasValue ? AppColors.ink : AppColors.faint,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (widget.enabled && widget.allowClear && hasValue)
                    GestureDetector(
                      onTap: () => widget.onChanged(null),
                      child: const Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: AppColors.faint,
                        ),
                      ),
                    )
                  else
                    const Icon(
                      Icons.calendar_month_outlined,
                      size: 17,
                      color: AppColors.muted,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.errorText!,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

/// Field showing a date and time with an in-app calendar and AM/PM time.
class DateTimePickerField extends StatefulWidget {
  const DateTimePickerField({
    super.key,
    this.label,
    required this.value,
    required this.onChanged,
    this.hint = 'Pilih tarikh & masa',
    this.errorText,
    this.enabled = true,
    this.minDate,
    this.minDateTime,
  });

  final String? label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final String hint;
  final String? errorText;
  final bool enabled;
  final DateTime? minDate;
  final DateTime? minDateTime;

  @override
  State<DateTimePickerField> createState() => _DateTimePickerFieldState();
}

class _DateTimePickerFieldState extends State<DateTimePickerField> {
  final _fieldKey = GlobalKey();

  static String label12(TimeOfDay time) {
    final hour = time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${time.period == DayPeriod.am ? 'AM' : 'PM'}';
  }

  Rect _anchorRect() {
    final box = _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box?.localToGlobal(Offset.zero) ?? Offset.zero;
    final size = box?.size ?? const Size(320, 46);
    return origin & size;
  }

  Future<void> _open() async {
    if (!widget.enabled) return;
    final current = widget.value;
    final result = await _openPopover(
      context,
      anchor: _anchorRect(),
      builder: (_) => _CalendarCard(
        initialDate: current,
        initialTime: current,
        withTime: true,
        canClear: current != null,
        minDate: widget.minDate,
        minDateTime: widget.minDateTime,
      ),
    );
    if (!mounted || result == null) return;
    if (result.cleared) {
      widget.onChanged(null);
    } else if (result.date != null) {
      widget.onChanged(result.date);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.value;
    final hasValue = current != null;
    final display = hasValue
        ? '${formatApiDate(_isoDate(current))} · ${label12(TimeOfDay.fromDateTime(current))}'
        : widget.hint;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(
            widget.label!,
            style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
          ),
          const SizedBox(height: 8),
        ],
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _open,
          child: Container(
            key: _fieldKey,
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: widget.enabled ? Colors.white : AppColors.bg,
              borderRadius: BorderRadius.circular(AppRadius.field),
              border: Border.all(
                color: widget.errorText != null
                    ? AppColors.danger
                    : AppColors.line,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    display,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.body.copyWith(
                      fontSize: 13,
                      color: hasValue ? AppColors.ink : AppColors.faint,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                if (widget.enabled && hasValue)
                  GestureDetector(
                    onTap: () => widget.onChanged(null),
                    child: const Padding(
                      padding: EdgeInsets.all(3),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: AppColors.faint,
                      ),
                    ),
                  )
                else
                  const Icon(
                    Icons.event_note_outlined,
                    size: 17,
                    color: AppColors.muted,
                  ),
              ],
            ),
          ),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: 6),
          Text(
            widget.errorText!,
            style: T.bodySm.copyWith(fontSize: 11, color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}
