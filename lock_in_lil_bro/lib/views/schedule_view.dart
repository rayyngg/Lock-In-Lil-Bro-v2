import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/views/edit_event_dialog.dart';
import 'package:lock_in_lil_bro/views/edit_task_dialog.dart';

abstract class ScheduleView extends StatefulWidget {
  const ScheduleView({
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
}

abstract class ScheduleViewState<T extends ScheduleView> extends State<T> {
  String completionMessage(Task task);

  Future<void> confirmCompleteTask(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Complete task'),
          content: Text(completionMessage(task)),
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

  Future<void> deleteTask(Task task) async {
    await widget.onTaskDeleted(task);
    setState(() {
      widget.tasks.remove(task);
    });
  }

  Future<void> deleteEvent(Event event) async {
    await widget.onEventDeleted(event);
    setState(() {
      widget.events.remove(event);
    });
  }

  Future<void> editTask(Task task) async {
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

  Future<void> editEvent(Event event) async {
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

  Widget taskTile(Task task, TextStyle? titleStyle) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: () => confirmCompleteTask(task),
      leading: Checkbox(
        value: task.isCompleted,
        onChanged: (value) {
          if (value == true) confirmCompleteTask(task);
        },
      ),
      title: Text(task.name, style: titleStyle),
      subtitle: Text(
        'Due ${task.dueDateLabel} at ${task.dueTimeLabel} - ${task.importanceLabel} - ${task.estimatedLabel}',
        style: task.isCompleted
            ? theme.textTheme.bodyMedium?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      trailing: _actions('task', () => editTask(task), () => deleteTask(task)),
    );
  }

  Widget eventTile(Event event, TextStyle? titleStyle) {
    return ListTile(
      leading: const Icon(Icons.event_available),
      title: Text(event.name, style: titleStyle),
      subtitle: Text('${event.dateLabel} at ${event.timeLabel}'),
      trailing: _actions(
        'event',
        () => editEvent(event),
        () => deleteEvent(event),
      ),
    );
  }

  Widget _actions(String item, VoidCallback edit, VoidCallback delete) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.edit_outlined),
          onPressed: edit,
          tooltip: 'Edit $item',
        ),
        IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: delete,
          tooltip: 'Delete $item',
        ),
      ],
    );
  }
}
