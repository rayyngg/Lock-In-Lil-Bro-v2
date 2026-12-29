import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/calendar_cosmetic.dart';
import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/services/calendar_cosmetic_service.dart';
import 'package:lock_in_lil_bro/services/event_repository.dart';
import 'package:lock_in_lil_bro/services/task_reminder_service.dart';
import 'package:lock_in_lil_bro/services/task_repository.dart';
import 'package:lock_in_lil_bro/theme/app_theme.dart';
import 'package:lock_in_lil_bro/views/auth_gate.dart';
import 'package:lock_in_lil_bro/views/big_bro_view.dart';
import 'package:lock_in_lil_bro/views/bro_insights_view.dart';
import 'package:lock_in_lil_bro/views/calendar_view.dart';
import 'package:lock_in_lil_bro/views/focus_view.dart';
import 'package:lock_in_lil_bro/views/profile_view.dart';
import 'package:lock_in_lil_bro/views/settings_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    publishableKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  await CalendarCosmeticService.loadCachedTheme();
  runApp(const MyApp());
  try {
    await TaskReminderService.instance.initialize(
      startAfter: WidgetsBinding.instance.endOfFrame,
    );
  } catch (error) {
    debugPrint('Could not initialize task reminders: $error');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: CalendarCosmeticService.equippedId,
      builder: (context, equippedId, _) {
        final cosmetic = CalendarCosmetic.byId(equippedId);
        return MaterialApp(
          title: 'Lock in Lil Bro',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.fromColors(
            primary: cosmetic.primaryColor,
            accent: cosmetic.accentColor,
            surface: cosmetic.surfaceColor,
          ),
          home: const AuthGate(
            authenticatedChild: MyHomePage(title: 'Lock in Lil Bro'),
          ),
        );
      },
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _selectedIndex = 0;
  List<Task> _tasks = const [];
  List<Event> _events = const [];
  final _pages = List<Widget?>.filled(5, null);
  DateTime _today = DateTime.now();
  int _activityVersion = 0;
  final TaskRepository _taskRepository = TaskRepository();
  final EventRepository _eventRepository = EventRepository();
  final TaskReminderService _taskReminderService = TaskReminderService.instance;
  late final AppLifecycleListener _lifecycle;

  static const _loading = Center(child: CircularProgressIndicator());
  Widget? _taskStatus = _loading;
  Widget? _eventStatus = _loading;

  @override
  void initState() {
    super.initState();
    _pages[_selectedIndex] = _page(_selectedIndex);
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!DateUtils.isSameDay(_today, DateTime.now())) {
          setState(_checkDay);
        }
        if (_taskStatus == null) _taskReminderService.refillIfNeeded(_tasks);
      },
    );
    unawaited(_loadTasks());
    unawaited(_loadEvents());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Widget _retry(String label, VoidCallback retry) => Center(
    child: TextButton.icon(
      onPressed: retry,
      icon: const Icon(Icons.refresh),
      label: Text('Retry loading $label'),
    ),
  );

  Future<void> _loadTasks() async {
    if (_taskStatus != _loading) {
      setState(() {
        _taskStatus = _loading;
        _refreshSchedule();
      });
    }
    final List<Task> tasks;
    try {
      tasks = await _taskRepository.fetchTasks();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _taskStatus = _retry('tasks', _loadTasks);
        _refreshSchedule();
      });
      return;
    }
    if (!mounted) return;
    setState(() {
      // Big Bro is available during startup. A slow initial read may or may
      // not already include a plan accepted while it was in flight.
      if (_tasks.isEmpty) {
        _tasks = tasks;
      } else {
        final savedIds = _tasks.map((task) => task.id).toSet();
        _tasks = [
          ...tasks.where((task) => !savedIds.contains(task.id)),
          ..._tasks,
        ];
        _sortByDeadline(_tasks);
      }
      _taskStatus = null;
      _refreshSchedule();
    });
    unawaited(_taskReminderService.scheduleRemindersForTasks(_tasks));
  }

  Future<void> _loadEvents() async {
    if (_eventStatus != _loading) {
      setState(() {
        _eventStatus = _loading;
        _refreshSchedule();
      });
    }
    final List<Event> events;
    try {
      events = await _eventRepository.fetchEvents();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _eventStatus = _retry('events', _loadEvents);
        _refreshSchedule();
      });
      return;
    }
    if (!mounted) return;
    _eventStatus = null;
    _saveEvents(events);
  }

  void _sortByDeadline(List<Task> tasks) {
    tasks.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  void _saveTasks(List<Task> tasks, {List<Task>? changed, Task? removed}) {
    setState(() {
      _tasks = tasks;
      _markActivity();
      _refreshSchedule();
    });
    if (_taskStatus == null) {
      unawaited(
        _taskReminderService.scheduleRemindersForTasks(
          _tasks,
          changed: changed,
          removed: removed,
        ),
      );
    }
  }

  void _acceptPlan(List<Task> saved) {
    final tasks = [..._tasks, ...saved];
    _sortByDeadline(tasks);
    _saveTasks(tasks, changed: saved);
  }

  void _updateTask(Task saved) {
    final index = _tasks.indexWhere((task) => task.id == saved.id);
    if (index < 0) return;
    if (saved.isCompleted) {
      _removeTask(saved);
      return;
    }
    final tasks = List.of(_tasks)..[index] = saved;
    _sortByDeadline(tasks);
    _saveTasks(tasks, changed: [saved]);
  }

  void _removeTask(Task task) {
    _saveTasks(_tasks.where((t) => t.id != task.id).toList(), removed: task);
  }

  void _saveEvents(List<Event> events) {
    setState(() {
      _events = events;
      _refreshSchedule();
    });
  }

  void _updateEvent(Event saved, {String? localId}) {
    final index = _events.indexWhere(
      (event) => event.id == (localId ?? saved.id),
    );
    if (index >= 0) _saveEvents(List.of(_events)..[index] = saved);
  }

  Future<void> _addTask(Task task) async {
    try {
      final savedTask = await _taskRepository.addTask(task);

      if (!mounted) return;
      _saveTasks([..._tasks, savedTask], changed: [savedTask]);
    } catch (error) {
      debugPrint('Error adding task: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save task. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _addEvent(Event event) async {
    final localEvent = event.copyWith(
      id: 'local-event-${DateTime.now().microsecondsSinceEpoch}',
    );

    _saveEvents([..._events, localEvent]);

    try {
      final savedEvent = await _eventRepository.addEvent(event);

      if (!mounted) return;
      _updateEvent(savedEvent, localId: localEvent.id);
    } catch (error) {
      debugPrint('Error adding event: $error');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Event was added locally, but could not be saved online yet.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _completeTask(Task task) async {
    if (task.id == null) {
      return;
    }

    try {
      final reward = await _taskRepository.completeTask(task.id!);

      if (!mounted) return;
      _removeTask(task);

      final completed = reward.task;
      final message = switch (reward.creditsAwarded) {
        1 => 'Task complete! +1 Bro Coin. Total: ${reward.totalCredits}',
        > 1 =>
          'Task complete! +${reward.creditsAwarded} Bro Coins. Total: ${reward.totalCredits}',
        _ when completed.broCoinsAwarded > 0 =>
          'Task complete! Your reward was already credited.',
        _ when completed.completedAt?.isAfter(completed.dueDate) == true =>
          'Task complete! Late tasks earn no Bro Coins.',
        _ =>
          'Task complete! You reached the limit of 10 task coins in the last 24 hours.',
      };
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      debugPrint('Error completing task: $error');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not complete task: $error')),
      );
    }
  }

  Future<void> _deleteTask(Task task) async {
    if (task.id == null) {
      return;
    }

    try {
      await _taskRepository.deleteTask(task.id!);
      if (!mounted) return;
      _removeTask(task);
    } catch (error) {
      debugPrint('Error deleting task: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete task. Please try again.'),
          ),
        );
      }
    }
  }

  Future<void> _deleteEvent(Event event) async {
    if (event.id == null || event.id!.startsWith('local-event-')) {
      if (!mounted) return;
      _saveEvents(List.of(_events)..remove(event));
      return;
    }

    try {
      await _eventRepository.deleteEvent(event.id!);
      if (!mounted) return;
      _saveEvents(_events.where((e) => e.id != event.id).toList());
    } catch (error) {
      debugPrint('Error deleting event: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete event. Please try again.'),
          ),
        );
      }
    }
  }

  void _checkDay() {
    final now = DateTime.now();
    if (DateUtils.isSameDay(_today, now)) return;
    _today = now;
    _markActivity();
    _refreshSchedule();
  }

  void _refreshSchedule() {
    for (final index in [0, 1]) {
      if (_pages[index] != null) {
        _pages[index] = _page(index);
      }
    }
  }

  void _onTapped(int index) {
    if (index == _selectedIndex) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _selectedIndex = index;
      _checkDay();
      // Keep visited tabs, including scroll positions and unsent drafts.
      final page = _pages[index];
      if (page == null ||
          (page is BroInsightsView &&
              page.activityVersion != _activityVersion)) {
        _pages[index] = _page(index);
      }
    });
  }

  Widget _page(int index) => switch (index) {
    0 => ProfileView(
      taskStatus: _taskStatus,
      eventStatus: _eventStatus,
      tasks: _tasks,
      events: _events,
      onTaskAdded: _addTask,
      onEventAdded: _addEvent,
      onTaskCompleted: _completeTask,
      onTaskDeleted: _deleteTask,
      onEventDeleted: _deleteEvent,
      onTaskUpdated: _updateTask,
      onEventUpdated: _updateEvent,
    ),
    1 => Column(
      children: [
        ?_taskStatus,
        if (_eventStatus != _taskStatus) ?_eventStatus,
        Expanded(
          child: CalendarView(
            tasks: _taskStatus == null ? _tasks : const [],
            events: _events,
            onTaskCompleted: _completeTask,
            onTaskDeleted: _deleteTask,
            onEventDeleted: _deleteEvent,
            onTaskUpdated: _updateTask,
            onEventUpdated: _updateEvent,
          ),
        ),
      ],
    ),
    2 => FocusView(onCompleted: () => setState(_markActivity)),
    3 => BigBroView(onPlanAccepted: _acceptPlan),
    4 => BroInsightsView(activityVersion: _activityVersion),
    _ => throw RangeError.index(index, _pages),
  };

  void _markActivity() {
    _activityVersion++;
    if (_selectedIndex == 4) _pages[4] = _page(4);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: MediaQuery.sizeOf(context).height < 500 ? 56 : null,
        leadingWidth: 104,
        leading: const Padding(
          padding: EdgeInsets.only(left: 26),
          child: Align(
            alignment: Alignment.centerLeft,
            child: LockLeafMark(size: 56),
          ),
        ),
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(widget.title)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 22),
            child: IconButton(
              tooltip: 'Settings',
              icon: const Icon(Icons.settings),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => const SettingsView()),
                );
              },
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            for (var i = 0; i < _pages.length; i++)
              TickerMode(
                enabled: i == _selectedIndex,
                child: _pages[i] ?? const SizedBox.shrink(),
              ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _selectedIndex,
        onTap: _onTapped,
        selectedItemColor: AppTheme.darkGreen,
        unselectedItemColor: AppTheme.charcoal,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w800),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
        backgroundColor: Theme.of(context).colorScheme.primary,
        elevation: 0,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.lock), label: 'Focus'),
          BottomNavigationBarItem(
            icon: Icon(Icons.psychology),
            label: 'Big Bro',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.insights_outlined),
            activeIcon: Icon(Icons.insights),
            label: 'Insights',
          ),
        ],
      ),
    );
  }
}
