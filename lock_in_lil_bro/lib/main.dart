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
  try {
    await TaskReminderService.instance.initialize();
  } catch (error) {
    debugPrint('Could not initialize task reminders: $error');
  }

  runApp(const MyApp());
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
  final List<Task> _tasks = [];
  final List<Event> _events = [];
  final TaskRepository _taskRepository = TaskRepository();
  final EventRepository _eventRepository = EventRepository();
  final TaskReminderService _taskReminderService = TaskReminderService.instance;
  late final AppLifecycleListener _lifecycle;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (!_isLoading) _taskReminderService.refillIfNeeded(_tasks);
      },
    );
    _loadData();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final tasks = await _taskRepository.fetchTasks();

      if (!mounted) return;
      setState(() {
        _tasks.clear();
        _tasks.addAll(tasks);
      });

      await _taskReminderService.scheduleRemindersForTasks(tasks);
    } catch (error) {
      debugPrint('Error loading tasks: $error');
    }

    try {
      final events = await _eventRepository.fetchEvents();

      if (!mounted) return;
      setState(() {
        _events.clear();
        _events.addAll(events);
      });
    } catch (error) {
      debugPrint('Error loading events: $error');
    }

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _addTask(Task task) async {
    try {
      final savedTask = await _taskRepository.addTask(task);

      if (!mounted) return;
      setState(() {
        _tasks.add(savedTask);
      });

      await _taskReminderService.scheduleRemindersForTasks(
        _tasks,
        added: savedTask,
      );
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

    setState(() {
      _events.add(localEvent);
    });

    try {
      final savedEvent = await _eventRepository.addEvent(event);

      if (!mounted) return;
      setState(() {
        final localIndex = _events.indexWhere(
          (existingEvent) => existingEvent.id == localEvent.id,
        );

        if (localIndex != -1) {
          _events[localIndex] = savedEvent;
        }
      });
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
      setState(() {
        _tasks.removeWhere((existingTask) => existingTask.id == task.id);
      });

      await _taskReminderService.scheduleRemindersForTasks(
        _tasks,
        removed: task,
      );

      if (!mounted) return;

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
      setState(() {
        _tasks.removeWhere((existingTask) => existingTask.id == task.id);
      });
      await _taskReminderService.scheduleRemindersForTasks(
        _tasks,
        removed: task,
      );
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
      setState(() {
        _events.remove(event);
      });
      return;
    }

    try {
      await _eventRepository.deleteEvent(event.id!);
      if (!mounted) return;
      setState(() {
        _events.removeWhere((existingEvent) => existingEvent.id == event.id);
      });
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

  bool _insightsStale = false;
  int _insightVersion = 0;

  void _onTapped(int index) {
    if (index == 4 && _insightsStale) {
      _insightVersion++;
      _insightsStale = false;
    }
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewOptions = [
      ProfileView(
        tasks: _tasks,
        events: _events,
        onTaskAdded: _addTask,
        onEventAdded: _addEvent,
        onTaskCompleted: _completeTask,
        onTaskDeleted: _deleteTask,
        onEventDeleted: _deleteEvent,
        onTasksChanged: _loadData,
        onEventsChanged: _loadData,
      ),
      CalendarView(
        tasks: _tasks,
        events: _events,
        onTaskCompleted: _completeTask,
        onTaskDeleted: _deleteTask,
        onEventDeleted: _deleteEvent,
        onTasksChanged: _loadData,
        onEventsChanged: _loadData,
      ),
      FocusView(onCompleted: () => _insightsStale = true),
      BigBroView(onPlanAccepted: _loadData),
      BroInsightsView(key: ValueKey(_insightVersion)),
    ];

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
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              bottom: false,
              child: IndexedStack(index: _selectedIndex, children: viewOptions),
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
