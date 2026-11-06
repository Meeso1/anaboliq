import 'package:flutter/material.dart';

import '../models/history_models.dart';

/// A compact month calendar for the history tab: it marks the local days on
/// which sessions occurred (including days with running sessions) and
/// navigates to a day's sessions on tap — orientation and day navigation,
/// per docs/specs/session-history.md.
///
/// Deliberately hand-rolled instead of adding a calendar package (minor
/// decision, TASK-0003): the marker model is a plain `Set<DateTime>` of
/// local day keys, which keeps the grid trivially testable and avoids a
/// dependency for one screen. Dumb widget per ADR-0004 — it renders the
/// inputs and forwards taps; the parent owns the displayed-month state.
class HistoryCalendar extends StatelessWidget {
  const HistoryCalendar({
    super.key,
    required this.month,
    required this.markedDays,
    required this.today,
    this.selectedDay,
    required this.onDaySelected,
    required this.onMonthChanged,
  });

  /// Any date within the displayed month.
  final DateTime month;

  /// Local day keys to mark (every day that has at least one session).
  final Set<DateTime> markedDays;

  /// The current local day, rendered with an outline.
  final DateTime today;

  /// The selected local day, if any, rendered filled.
  final DateTime? selectedDay;

  /// A day cell was tapped.
  final ValueChanged<DateTime> onDaySelected;

  /// The month switcher was used; the argument is the first day of the new
  /// month.
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

    // Column offset of the 1st within the grid: MaterialLocalizations'
    // firstDayOfWeekIndex is 0-based with 0 = Sunday, matching
    // `DateTime.weekday % 7` (Sunday 7 → 0).
    final leadingBlanks =
        (firstOfMonth.weekday % 7 - localizations.firstDayOfWeekIndex + 7) %
            7;
    final cellCount = leadingBlanks + daysInMonth;
    final rows = (cellCount + 6) ~/ 7;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MonthHeader(month: firstOfMonth, onMonthChanged: onMonthChanged),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Center(
                    child: Text(
                      localizations
                          .narrowWeekdays[
                              (i + localizations.firstDayOfWeekIndex) % 7]
                          .toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
            ],
          ),
          for (var row = 0; row < rows; row++)
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: _cellFor(
                      context,
                      index: row * 7 + column,
                      leadingBlanks: leadingBlanks,
                      daysInMonth: daysInMonth,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  /// The grid cell at the flat [index]: blank before the month starts or
  /// after it ends, otherwise the day's tappable cell.
  Widget _cellFor(
    BuildContext context, {
    required int index,
    required int leadingBlanks,
    required int daysInMonth,
  }) {
    final dayNumber = index - leadingBlanks + 1;
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox(height: _cellHeight);
    }
    final day = DateTime(month.year, month.month, dayNumber);
    return _DayCell(
      key: Key('calendarDay-${formatDayKey(day)}'),
      day: day,
      marked: markedDays.contains(day),
      selected: selectedDay != null && isSameDay(selectedDay!, day),
      isToday: isSameDay(today, day),
      onSelected: () => onDaySelected(day),
    );
  }
}

/// Height of one calendar row, uniform across day and blank cells so the
/// grid lines up.
const double _cellHeight = 48;

/// Header row of the calendar: the month label with previous/next switches.
class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.month, required this.onMonthChanged});

  final DateTime month;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return Row(
      children: [
        IconButton(
          key: const Key('calendarPreviousMonth'),
          tooltip: 'Previous month',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => onMonthChanged(
            DateTime(month.year, month.month - 1, 1),
          ),
        ),
        Expanded(
          child: Center(
            child: Text(
              localizations.formatMonthYear(month),
              key: const Key('calendarMonthLabel'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        IconButton(
          key: const Key('calendarNextMonth'),
          tooltip: 'Next month',
          icon: const Icon(Icons.chevron_right),
          onPressed: () =>
              onMonthChanged(DateTime(month.year, month.month + 1, 1)),
        ),
      ],
    );
  }
}

/// One tappable day cell: the day number in a circle (filled when selected,
/// outlined for today) and the session marker dot underneath.
class _DayCell extends StatelessWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.marked,
    required this.selected,
    required this.isToday,
    required this.onSelected,
  });

  final DateTime day;
  final bool marked;
  final bool selected;
  final bool isToday;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: _cellHeight,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onSelected,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: selected ? colors.primary : null,
                shape: CircleBorder(
                  side: selected
                      ? BorderSide.none
                      : isToday
                          ? BorderSide(color: colors.primary)
                          : BorderSide.none,
                ),
              ),
              child: Text(
                '${day.day}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: selected ? colors.onPrimary : null,
                      fontWeight: isToday || marked ? FontWeight.w600 : null,
                    ),
              ),
            ),
            const SizedBox(height: 2),
            // Marker slot, reserved on every cell so the rows stay aligned.
            SizedBox(
              height: 6,
              width: 6,
              child: marked
                  ? DecoratedBox(
                      key: Key('calendarDayMarker-${formatDayKey(day)}'),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.primary,
                      ),
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
