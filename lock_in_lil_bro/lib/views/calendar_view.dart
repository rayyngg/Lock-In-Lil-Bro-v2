import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';
import 'package:lock_in_lil_bro/views/schedule_view.dart';

class CalendarView extends ScheduleView {
  const CalendarView({
    super.key,
    required super.tasks,
    required super.events,
    required super.onTaskCompleted,
    required super.onTaskDeleted,
    required super.onEventDeleted,
    super.onTaskUpdated,
    super.onEventUpdated,
  });

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends ScheduleViewState<CalendarView> {
  late DateTime _visibleMonth;
  late DateTime _selectedDate;
  late List<DateTime?> _monthCells = _buildMonthCells();
  late Map<DateTime, List<Task>> _tasksByDay = _byDay(
    widget.tasks,
    (t) => t.dueDate,
  );
  late Map<DateTime, List<Event>> _eventsByDay = _byDay(
    widget.events,
    (e) => e.eventDate,
  );
  CalendarCosmetic _cosmetic = CalendarCosmetic.defaultCosmetic;

  static const List<String> _weekDays = [
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  static const List<String> _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _visibleMonth = DateTime(_selectedDate.year, _selectedDate.month);
    CalendarCosmeticService.equippedId.addListener(_onCosmeticChanged);
    _cosmetic = CalendarCosmetic.byId(CalendarCosmeticService.equippedId.value);
  }

  void _onCosmeticChanged() {
    if (!mounted) return;
    setState(() {
      _cosmetic = CalendarCosmetic.byId(
        CalendarCosmeticService.equippedId.value,
      );
    });
  }

  @override
  void dispose() {
    CalendarCosmeticService.equippedId.removeListener(_onCosmeticChanged);
    super.dispose();
  }

  @override
  void didUpdateWidget(CalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tasks != oldWidget.tasks) {
      _tasksByDay = _byDay(widget.tasks, (task) => task.dueDate);
    }
    if (widget.events != oldWidget.events) {
      _eventsByDay = _byDay(widget.events, (event) => event.eventDate);
    }
  }

  void _changeMonth(int offset) {
    setState(() {
      _visibleMonth = DateTime(
        _visibleMonth.year,
        _visibleMonth.month + offset,
      );
      _monthCells = _buildMonthCells();
    });
  }

  List<DateTime?> _buildMonthCells() {
    final firstDayOfMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month,
      1,
    );
    final daysInMonth = DateTime(
      _visibleMonth.year,
      _visibleMonth.month + 1,
      0,
    ).day;
    final leadingEmpty = firstDayOfMonth.weekday % 7;
    final totalCells = ((leadingEmpty + daysInMonth) / 7).ceil() * 7;

    return List<DateTime?>.generate(totalCells, (index) {
      final dayIndex = index - leadingEmpty + 1;
      if (dayIndex < 1 || dayIndex > daysInMonth) {
        return null;
      }
      return DateTime(_visibleMonth.year, _visibleMonth.month, dayIndex);
    });
  }

  Map<DateTime, List<T>> _byDay<T>(List<T> items, DateTime Function(T) date) {
    final groups = <DateTime, List<T>>{};
    for (final item in items) {
      final key = DateUtils.dateOnly(date(item));
      groups.putIfAbsent(key, () => []).add(item);
    }
    for (final group in groups.values) {
      group.sort((a, b) => date(a).compareTo(date(b)));
    }
    return groups;
  }

  @override
  String completionMessage(Task task) =>
      'Mark "${task.name}" as completed? This will remove it from your tasks.';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthLabel =
        '${_monthNames[_visibleMonth.month - 1]} ${_visibleMonth.year}';

    final selectedDay = DateUtils.dateOnly(_selectedDate);
    final selectedTasks = _tasksByDay[selectedDay] ?? const [];
    final selectedEvents = _eventsByDay[selectedDay] ?? const [];
    final header = SliverToBoxAdapter(
      child: RepaintBoundary(child: _buildCalendarHeader(theme, monthLabel)),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: NestedScrollView(
          headerSliverBuilder: (_, _) => [header],
          body: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: selectedTasks.isEmpty && selectedEvents.isEmpty
                ? ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      Text(
                        'No tasks or events yet.',
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'When you add tasks or events in Profile, they can appear here on the selected date.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                : Material(
                    type: MaterialType.transparency,
                    child: ListView.separated(
                      itemCount: selectedTasks.length + selectedEvents.length,
                      separatorBuilder: (_, _) => const Divider(height: 16),
                      itemBuilder: (context, index) {
                        if (index >= selectedTasks.length) {
                          final event =
                              selectedEvents[index - selectedTasks.length];
                          return eventTile(event, theme.textTheme.bodyLarge);
                        }

                        return taskTile(
                          selectedTasks[index],
                          theme.textTheme.bodyLarge,
                        );
                      },
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // The outer scroll view owns scrolling. These fixed seven-column rows
  // don't need independent viewports, scroll controllers or shrink wrapping.
  Widget _grid({required double height, required List<Widget> cells}) {
    return Column(
      spacing: 8,
      children: [
        for (var i = 0; i < cells.length; i += 7)
          SizedBox(
            height: height,
            child: Row(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + 7; j++) Expanded(child: cells[j]),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildCalendarHeader(ThemeData theme, String monthLabel) {
    final today = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              onPressed: () => _changeMonth(-1),
              icon: const Icon(Icons.chevron_left),
              tooltip: 'Previous month',
            ),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  monthLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: () => _changeMonth(1),
              icon: const Icon(Icons.chevron_right),
              tooltip: 'Next month',
            ),
          ],
        ),
        const SizedBox(height: 8),
        _grid(
          height: 40,
          cells: [
            for (final weekday in _weekDays)
              Center(
                child: Text(
                  weekday,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: _cosmetic.surfaceColor,
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.all(12),
          child: _grid(
            height: (MediaQuery.sizeOf(context).width / 10).clamp(40.0, 64.0),
            cells: _monthCells.map((date) {
              if (date == null) {
                return const SizedBox.shrink();
              }

              final isToday = DateUtils.isSameDay(date, today);
              final isSelected = DateUtils.isSameDay(date, _selectedDate);
              final hasTasks = _tasksByDay.containsKey(date);
              final hasEvents = _eventsByDay.containsKey(date);

              return GestureDetector(
                onTap: !isSelected
                    ? () => setState(() {
                        _selectedDate = date;
                      })
                    : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _cosmetic.primaryColor
                        : isToday
                        ? _cosmetic.accentColor.withValues(alpha: 0.35)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? _cosmetic.primaryColor
                          : theme.colorScheme.outline,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.center,
                        child: Text(
                          '${date.day}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: isSelected
                                ? theme.colorScheme.onPrimary
                                : theme.colorScheme.onSurface,
                            fontWeight: isSelected || isToday
                                ? FontWeight.w700
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (hasTasks || hasEvents)
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (hasTasks)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? theme.colorScheme.onPrimary
                                          : _cosmetic.primaryColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                if (hasTasks && hasEvents)
                                  const SizedBox(width: 3),
                                if (hasEvents)
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? theme.colorScheme.onPrimary
                                          : _cosmetic.accentColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Selected date',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${_monthNames[_selectedDate.month - 1]} ${_selectedDate.day}, ${_selectedDate.year}',
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
