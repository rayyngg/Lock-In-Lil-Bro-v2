import 'package:flutter/material.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';
import 'package:lock_in_lil_bro/views/edit_event_dialog.dart';
import 'package:lock_in_lil_bro/views/edit_task_dialog.dart';

class CalendarView extends StatefulWidget {
  const CalendarView({
    super.key,
    required this.tasks,
    required this.events,
    required this.onTaskCompleted,
    required this.onTaskDeleted,
    required this.onEventDeleted,
    this.onTasksChanged,
    this.onEventsChanged,
  });

  final List<Task> tasks;
  final List<Event> events;
  final Future<void> Function(Task) onTaskCompleted;
  final Future<void> Function(Task) onTaskDeleted;
  final Future<void> Function(Event) onEventDeleted;
  final Future<void> Function()? onTasksChanged;
  final Future<void> Function()? onEventsChanged;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  DateTime _visibleMonth = DateTime.now();
  DateTime _selectedDate = DateTime.now();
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
    CalendarCosmeticService.loadEquipped();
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

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  DateTime _normalizeDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  void _goToPreviousMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month - 1);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _visibleMonth = DateTime(_visibleMonth.year, _visibleMonth.month + 1);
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

  Future<void> _confirmCompleteTask(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Complete task'),
          content: Text(
            'Mark "${task.name}" as completed? This will remove it from your tasks.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Complete'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await widget.onTaskCompleted(task);
      setState(() {
        widget.tasks.remove(task);
      });
    }
  }

  Future<void> _deleteTask(Task task) async {
    await widget.onTaskDeleted(task);
    setState(() {
      widget.tasks.remove(task);
    });
  }

  Future<void> _deleteEvent(Event event) async {
    await widget.onEventDeleted(event);
    setState(() {
      widget.events.remove(event);
    });
  }

  Future<void> _editTask(Task task) async {
    final didUpdate = await showDialog<bool>(
      context: context,
      builder: (context) {
        return EditTaskDialog(task: task);
      },
    );

    if (didUpdate == true) {
      await widget.onTasksChanged?.call();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Task updated.')));
      }
    }
  }

  Future<void> _editEvent(Event event) async {
    final updatedEvent = await showDialog<Event?>(
      context: context,
      builder: (context) {
        return EditEventDialog(event: event);
      },
    );

    if (updatedEvent != null) {
      await widget.onEventsChanged?.call();

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Event updated.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthLabel =
        '${_monthNames[_visibleMonth.month - 1]} ${_visibleMonth.year}';

    final Map<DateTime, List<Task>> tasksByDate = {};
    for (final task in widget.tasks) {
      final key = _normalizeDate(task.dueDate);
      tasksByDate.putIfAbsent(key, () => []).add(task);
    }
    for (final dayTasks in tasksByDate.values) {
      dayTasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    }

    final Map<DateTime, List<Event>> eventsByDate = {};
    for (final event in widget.events) {
      final key = _normalizeDate(event.eventDate);
      eventsByDate.putIfAbsent(key, () => []).add(event);
    }
    for (final dayEvents in eventsByDate.values) {
      dayEvents.sort((a, b) => a.eventDate.compareTo(b.eventDate));
    }

    final selectedTasks = tasksByDate[_normalizeDate(_selectedDate)] ?? [];
    final selectedEvents = eventsByDate[_normalizeDate(_selectedDate)] ?? [];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: _goToPreviousMonth,
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Previous month',
                ),
                Text(
                  monthLabel,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: _goToNextMonth,
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Next month',
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [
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
              child: GridView.count(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: _buildMonthCells().map((date) {
                  if (date == null) {
                    return const SizedBox.shrink();
                  }

                  final isToday = _isSameDay(date, DateTime.now());
                  final isSelected = _isSameDay(date, _selectedDate);
                  final isCurrentMonth = date.month == _visibleMonth.month;

                  final hasTasks = tasksByDate.containsKey(
                    _normalizeDate(date),
                  );
                  final hasEvents = eventsByDate.containsKey(
                    _normalizeDate(date),
                  );

                  return GestureDetector(
                    onTap: isCurrentMonth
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
                              : isCurrentMonth
                              ? theme.colorScheme.outline
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: 0.12,
                                ),
                        ),
                      ),
                      child: Stack(
                        children: [
                          Align(
                            alignment: Alignment.center,
                            child: Text(
                              '${date.day}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: isCurrentMonth
                                    ? isSelected
                                          ? theme.colorScheme.onPrimary
                                          : theme.colorScheme.onSurface
                                    : theme.colorScheme.onSurface.withValues(
                                        alpha: 0.40,
                                      ),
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
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: selectedTasks.isEmpty && selectedEvents.isEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                    : ListView.separated(
                        itemCount: selectedTasks.length + selectedEvents.length,
                        separatorBuilder: (_, _) => const Divider(height: 16),
                        itemBuilder: (context, index) {
                          if (index >= selectedTasks.length) {
                            final event =
                                selectedEvents[index - selectedTasks.length];
                            return ListTile(
                              leading: const Icon(Icons.event_available),
                              title: Text(
                                event.name,
                                style: theme.textTheme.bodyLarge,
                              ),
                              subtitle: Text(
                                '${event.dateLabel} at ${event.timeLabel}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () => _editEvent(event),
                                    tooltip: 'Edit event',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () {
                                      _deleteEvent(event);
                                    },
                                    tooltip: 'Delete event',
                                  ),
                                ],
                              ),
                            );
                          }

                          final task = selectedTasks[index];
                          return ListTile(
                            onTap: () => _confirmCompleteTask(task),
                            leading: Checkbox(
                              value: task.isCompleted,
                              onChanged: (value) {
                                if (value == true) {
                                  _confirmCompleteTask(task);
                                }
                              },
                            ),
                            title: Text(
                              task.name,
                              style: theme.textTheme.bodyLarge,
                            ),
                            subtitle: Text(
                              'Due ${task.dueDateLabel} at ${task.dueTimeLabel} - ${task.importanceLabel} - ${task.estimatedLabel}',
                              style: task.isCompleted
                                  ? theme.textTheme.bodyMedium?.copyWith(
                                      decoration: TextDecoration.lineThrough,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    )
                                  : null,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: () => _editTask(task),
                                  tooltip: 'Edit task',
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () {
                                    _deleteTask(task);
                                  },
                                  tooltip: 'Delete task',
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
