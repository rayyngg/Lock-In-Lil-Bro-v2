import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/views/add_event_view.dart';
import 'package:lock_in_lil_bro/views/add_task_view.dart';
import 'package:lock_in_lil_bro/views/edit_event_dialog.dart';
import 'package:lock_in_lil_bro/views/edit_task_dialog.dart';
import 'package:lock_in_lil_bro/widget/add_task.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({
    super.key,
    required this.tasks,
    required this.events,
    required this.onTaskAdded,
    required this.onEventAdded,
    required this.onTaskCompleted,
    required this.onTaskDeleted,
    required this.onEventDeleted,
    this.onTasksChanged,
    this.onEventsChanged,
  });

  final List<Task> tasks;
  final List<Event> events;
  final Future<void> Function(Task) onTaskAdded;
  final Future<void> Function(Event) onEventAdded;
  final Future<void> Function(Task) onTaskCompleted;
  final Future<void> Function(Task) onTaskDeleted;
  final Future<void> Function(Event) onEventDeleted;
  final Future<void> Function()? onTasksChanged;
  final Future<void> Function()? onEventsChanged;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  String _sortOption = 'Default';

  int _importanceScore(TaskImportance importance) {
    switch (importance) {
      case TaskImportance.low:
        return 1;
      case TaskImportance.medium:
        return 2;
      case TaskImportance.high:
        return 3;
    }
  }

  double _algorithmScore(Task task, List<Task> tasks) {
    final today = DateTime.now();
    final normalizedToday = DateTime(today.year, today.month, today.day);
    final dueDate = DateTime(
      task.dueDate.year,
      task.dueDate.month,
      task.dueDate.day,
    );
    final daysUntilDue = dueDate.difference(normalizedToday).inDays;
    final maxDaysUntilDue = tasks
        .map((task) {
          final date = DateTime(
            task.dueDate.year,
            task.dueDate.month,
            task.dueDate.day,
          );
          return date.difference(normalizedToday).inDays;
        })
        .reduce((maxDays, days) => days > maxDays ? days : maxDays);
    final maxEstimatedHours = tasks
        .map((task) => task.estimatedDuration.inMinutes / 60)
        .reduce((maxHours, hours) => hours > maxHours ? hours : maxHours);

    final importanceScore = _importanceScore(task.importance) / 3;
    final dueDateScore = maxDaysUntilDue <= 0
        ? 1.0
        : 1 - (daysUntilDue.clamp(0, maxDaysUntilDue) / maxDaysUntilDue);
    final hoursScore = maxEstimatedHours <= 0
        ? 0.0
        : (task.estimatedDuration.inMinutes / 60) / maxEstimatedHours;

    return (importanceScore * 0.4) + (dueDateScore * 0.3) + (hoursScore * 0.3);
  }

  List<Task> _rankTasks(List<Task> tasks) {
    if (tasks.isEmpty) {
      return tasks;
    }

    switch (_sortOption) {
      case 'Due date':
        final dueDateTasks = List<Task>.from(tasks);
        dueDateTasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));
        return dueDateTasks;
      case 'Algorithm':
        final algorithmTasks = List<Task>.from(tasks);
        algorithmTasks.sort((a, b) {
          final scoreComparison = _algorithmScore(
            b,
            tasks,
          ).compareTo(_algorithmScore(a, tasks));
          if (scoreComparison != 0) {
            return scoreComparison;
          }
          return a.dueDate.compareTo(b.dueDate);
        });
        return algorithmTasks;
      default:
        return tasks;
    }
  }

  Future<void> _openAddTask(BuildContext context) async {
    final task = await Navigator.of(
      context,
    ).push<Task>(MaterialPageRoute(builder: (_) => const AddTaskView()));

    if (task != null) {
      await widget.onTaskAdded(task);
    }
  }

  Future<void> _openAddEvent(BuildContext context) async {
    final currentUserId = Supabase.instance.client.auth.currentUser?.id;

    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to create event: no authenticated user.'),
        ),
      );
      return;
    }

    final event = await Navigator.of(context).push<Event>(
      MaterialPageRoute(builder: (_) => AddEventView(profileId: currentUserId)),
    );

    if (event != null) {
      await widget.onEventAdded(event);
    }
  }

  Future<void> _confirmCompleteTask(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Complete task'),
          content: Text(
            'Did you really complete "${task.name}"? This will remove it from your tasks.',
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

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Task updated.')));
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

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Event updated.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tasks = widget.tasks;
    final sortedTasks = _rankTasks(tasks);
    final sortedEvents = List<Event>.from(widget.events)
      ..sort((a, b) => a.eventDate.compareTo(b.eventDate));

    return SafeArea(
      child: DefaultTabController(
        length: 2,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'Tasks'),
                  Tab(text: 'Events'),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: TabBarView(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AddTask(onPressed: () => _openAddTask(context)),
                        const SizedBox(height: 16),
                        Text(
                          'Your tasks',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Rank by:',
                              style: theme.textTheme.titleMedium,
                            ),
                            DropdownButton<String>(
                              value: _sortOption,
                              items: const [
                                DropdownMenuItem(
                                  value: 'Default',
                                  child: Text('Default'),
                                ),
                                DropdownMenuItem(
                                  value: 'Due date',
                                  child: Text('Due date'),
                                ),
                                DropdownMenuItem(
                                  value: 'Algorithm',
                                  child: Text('Recommended'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() {
                                    _sortOption = value;
                                  });
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: sortedTasks.isEmpty
                              ? Center(
                                  child: Text(
                                    'No tasks yet. Tap the plus button to add one.',
                                    style: theme.textTheme.bodyLarge,
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: sortedTasks.length,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 16),
                                  itemBuilder: (context, index) {
                                    final task = sortedTasks[index];
                                    return Dismissible(
                                      key: ObjectKey(task),
                                      direction: DismissDirection.endToStart,
                                      background: Container(
                                        alignment: Alignment.centerRight,
                                        padding: const EdgeInsets.only(
                                          right: 16,
                                        ),
                                        color: Colors.red,
                                        child: const Icon(
                                          Icons.delete,
                                          color: Colors.white,
                                        ),
                                      ),
                                      onDismissed: (_) => _deleteTask(task),
                                      child: ListTile(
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
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        subtitle: Text(
                                          'Due ${task.dueDateLabel} at ${task.dueTimeLabel} - ${task.importanceLabel} - ${task.estimatedLabel}',
                                          style: task.isCompleted
                                              ? theme.textTheme.bodyMedium
                                                    ?.copyWith(
                                                      decoration: TextDecoration
                                                          .lineThrough,
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    )
                                              : null,
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                              ),
                                              onPressed: () => _editTask(task),
                                              tooltip: 'Edit task',
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                              ),
                                              onPressed: () =>
                                                  _deleteTask(task),
                                              tooltip: 'Delete task',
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text('Add Event'),
                            IconButton(
                              icon: const Icon(Icons.add),
                              iconSize: 30,
                              color: Colors.black,
                              onPressed: () => _openAddEvent(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Your events',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: sortedEvents.isEmpty
                              ? Center(
                                  child: Text(
                                    'No events yet. Tap the plus button to add one.',
                                    style: theme.textTheme.bodyLarge,
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              : ListView.separated(
                                  itemCount: sortedEvents.length,
                                  separatorBuilder: (_, _) =>
                                      const Divider(height: 16),
                                  itemBuilder: (context, index) {
                                    final event = sortedEvents[index];
                                    return Dismissible(
                                      key: ObjectKey(event),
                                      direction: DismissDirection.endToStart,
                                      background: Container(
                                        alignment: Alignment.centerRight,
                                        padding: const EdgeInsets.only(
                                          right: 16,
                                        ),
                                        color: Colors.red,
                                        child: const Icon(
                                          Icons.delete,
                                          color: Colors.white,
                                        ),
                                      ),
                                      onDismissed: (_) => _deleteEvent(event),
                                      child: ListTile(
                                        leading: const Icon(
                                          Icons.event_available,
                                        ),
                                        title: Text(
                                          event.name,
                                          style: theme.textTheme.titleMedium,
                                        ),
                                        subtitle: Text(
                                          '${event.dateLabel} at ${event.timeLabel}',
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              icon: const Icon(
                                                Icons.edit_outlined,
                                              ),
                                              onPressed: () => _editEvent(event),
                                              tooltip: 'Edit event',
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                              ),
                                              onPressed: () => _deleteEvent(event),
                                              tooltip: 'Delete event',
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
