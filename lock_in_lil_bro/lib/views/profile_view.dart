import 'dart:math' show max;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/views/add_event_view.dart';
import 'package:lock_in_lil_bro/views/add_task_view.dart';
import 'package:lock_in_lil_bro/views/schedule_view.dart';

class ProfileView extends ScheduleView {
  const ProfileView({
    super.key,
    required super.tasks,
    required super.events,
    required this.onTaskAdded,
    required this.onEventAdded,
    required super.onTaskCompleted,
    required super.onTaskDeleted,
    required super.onEventDeleted,
    super.onTasksChanged,
    super.onEventsChanged,
  });

  final Future<void> Function(Task) onTaskAdded;
  final Future<void> Function(Event) onEventAdded;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ScheduleViewState<ProfileView> {
  String _sortOption = 'Default';

  double _algorithmScore(Task task, List<Task> tasks) {
    final today = DateUtils.dateOnly(DateTime.now());
    int daysRemaining(Task item) =>
        DateUtils.dateOnly(item.dueDate).difference(today).inDays;

    final daysUntilDue = daysRemaining(task);
    final maxDaysUntilDue = tasks.map(daysRemaining).reduce(max);
    final maxEstimatedHours = tasks
        .map((task) => task.estimatedDuration.inMinutes / 60)
        .reduce(max);

    final importanceScore = task.importance.score / 3;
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

  Widget _addRow(String label, VoidCallback onPressed) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        IconButton(
          icon: const Icon(Icons.add),
          iconSize: 30,
          color: Colors.black,
          onPressed: onPressed,
        ),
      ],
    );
  }

  Widget _dismissible<T>(
    T item,
    List<T> items,
    Future<void> Function(T) onDelete,
    Widget child,
  ) {
    return Dismissible(
      key: ObjectKey(item),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      // Only the parent removes an item after a successful database write.
      confirmDismiss: (_) async {
        await onDelete(item);
        return !items.contains(item);
      },
      child: child,
    );
  }

  @override
  String completionMessage(Task task) =>
      'Did you really complete "${task.name}"? This will remove it from your tasks.';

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
                        _addRow('Add Task', () => _openAddTask(context)),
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
                            Flexible(
                              child: DropdownButton<String>(
                                isExpanded: true,
                                alignment: AlignmentDirectional.centerEnd,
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
                                    return _dismissible(
                                      task,
                                      widget.tasks,
                                      deleteTask,
                                      taskTile(
                                        task,
                                        theme.textTheme.titleMedium,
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
                        _addRow('Add Event', () => _openAddEvent(context)),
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
                                    return _dismissible(
                                      event,
                                      widget.events,
                                      deleteEvent,
                                      eventTile(
                                        event,
                                        theme.textTheme.titleMedium,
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
