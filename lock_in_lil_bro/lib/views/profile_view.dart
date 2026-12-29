import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/models/task_order.dart';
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
    super.onTaskUpdated,
    super.onEventUpdated,
    this.taskStatus,
    this.eventStatus,
  });

  final Future<void> Function(Task) onTaskAdded;
  final Future<void> Function(Event) onEventAdded;
  final Widget? taskStatus;
  final Widget? eventStatus;

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends ScheduleViewState<ProfileView> {
  String _sortOption = 'Default';

  late TaskOrder _order = TaskOrder(widget.tasks);
  late List<Event> _events = _sortEvents();

  List<Event> _sortEvents() =>
      List.of(widget.events)
        ..sort((a, b) => a.eventDate.compareTo(b.eventDate));

  @override
  void didUpdateWidget(ProfileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.tasks != oldWidget.tasks) _order = TaskOrder(widget.tasks);
    if (widget.events != oldWidget.events) _events = _sortEvents();
  }

  Future<void> _openAddTask(BuildContext context) async {
    final task = await Navigator.of(
      context,
    ).push<Task>(MaterialPageRoute(builder: (_) => const AddTaskView()));

    if (mounted && task != null) {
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

    if (mounted && event != null) {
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
        return false;
      },
      child: child,
    );
  }

  @override
  String completionMessage(Task task) =>
      'Did you really complete "${task.name}"? This will remove it from your tasks.';

  // Keep the controls pinned on tall screens. In short windows (including
  // landscape or an open keyboard) scroll them with the list.
  Widget _section({
    required List<Widget> controls,
    required String emptyLabel,
    required int count,
    required IndexedWidgetBuilder itemBuilder,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxHeight < 300;
        final list = CustomScrollView(
          slivers: [
            if (compact) SliverList.list(children: controls),
            if (count == 0)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Text(
                    emptyLabel,
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              SliverList.separated(
                itemCount: count,
                separatorBuilder: (_, _) => const Divider(height: 16),
                itemBuilder: itemBuilder,
              ),
          ],
        );
        if (compact) return list;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...controls,
            Expanded(child: list),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sortedTasks = switch (_sortOption) {
      'Due date' => _order.byDueDate,
      'Algorithm' => _order.recommended(DateTime.now()),
      _ => widget.tasks,
    };
    final sortedEvents = _events;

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
                    widget.taskStatus ??
                        _section(
                          controls: [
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
                          ],
                          emptyLabel:
                              'No tasks yet. Tap the plus button to add one.',
                          count: sortedTasks.length,
                          itemBuilder: (context, index) {
                            final task = sortedTasks[index];
                            return _dismissible(
                              task,
                              deleteTask,
                              taskTile(task, theme.textTheme.titleMedium),
                            );
                          },
                        ),
                    widget.eventStatus ??
                        _section(
                          controls: [
                            _addRow('Add Event', () => _openAddEvent(context)),
                            const SizedBox(height: 16),
                            Text(
                              'Your events',
                              style: theme.textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          emptyLabel:
                              'No events yet. Tap the plus button to add one.',
                          count: sortedEvents.length,
                          itemBuilder: (context, index) {
                            final event = sortedEvents[index];
                            return _dismissible(
                              event,
                              deleteEvent,
                              eventTile(event, theme.textTheme.titleMedium),
                            );
                          },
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
