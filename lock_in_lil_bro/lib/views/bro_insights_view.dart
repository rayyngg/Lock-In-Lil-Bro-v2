import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/bro_insight.dart';
import 'package:lock_in_lil_bro/services/bro_insight_service.dart';

class BroInsightsView extends StatefulWidget {
  const BroInsightsView({super.key, this.activityVersion = 0});

  final int activityVersion;

  @override
  State<BroInsightsView> createState() => _BroInsightsViewState();
}

class _BroInsightsViewState extends State<BroInsightsView> {
  final BroInsightService _service = BroInsightService();

  BroInsight? _insight;
  bool _isLoading = false;
  bool _isForceRefreshing = false;
  String? _error;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _loadInsight();
  }

  @override
  void didUpdateWidget(BroInsightsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activityVersion != widget.activityVersion) {
      _loadInsight();
    }
  }

  Future<void> _loadInsight({bool forceRefresh = false}) async {
    if (!mounted || (forceRefresh && _isLoading)) return;
    final request = ++_request;

    setState(() {
      _isLoading = true;
      _isForceRefreshing = forceRefresh;
      _error = null;
    });

    try {
      final data = await _service.fetchBroInsight(forceRefresh: forceRefresh);

      final insight = BroInsight.fromMap(data);

      if (mounted && request == _request) _insight = insight;
    } catch (error) {
      if (mounted && request == _request) _error = error.toString();
    } finally {
      if (mounted && request == _request) {
        setState(() {
          _isLoading = false;
          _isForceRefreshing = false;
        });
      }
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'Unknown';
    }

    return '${date.month}/${date.day}/${date.year}';
  }

  String _formatDateTime(DateTime? date) {
    if (date == null) {
      return 'Unknown';
    }

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.month}/${date.day}/${date.year} $hour:$minute';
  }

  Widget _sectionCard({
    required String title,
    required Widget child,
    IconData? icon,
  }) {
    final theme = Theme.of(context);

    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget _bulletList(List<String> items) {
    if (items.isEmpty) {
      return const Text('Not enough data yet.');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: items.map((item) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('• '),
              Expanded(child: Text(item)),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMetricChips(BroInsight insight) {
    final focus = insight.metrics['focus'];
    final tasks = insight.metrics['tasks'];

    final focusMap = focus is Map ? Map<String, dynamic>.from(focus) : {};
    final tasksMap = tasks is Map ? Map<String, dynamic>.from(tasks) : {};

    final totalSessions = focusMap['total_sessions']?.toString() ?? '0';
    final completedSessions = focusMap['completed_sessions']?.toString() ?? '0';
    final totalFocusMinutes =
        focusMap['total_focus_minutes']?.toString() ?? '0';
    final averageSessionMinutes =
        focusMap['average_session_minutes']?.toString() ?? '0';
    final totalDisruptions = focusMap['total_disruptions']?.toString() ?? '0';

    final completedTasks = tasksMap['completed_task_count']?.toString() ?? '0';
    final completedThisPeriod =
        tasksMap['completed_this_period']?.toString() ?? '0';
    final lateTasks = tasksMap['late_task_count']?.toString() ?? '0';
    final earlyTasks = tasksMap['early_task_count']?.toString() ?? '0';
    final onTimeOrEarly =
        tasksMap['on_time_or_early_task_count']?.toString() ?? '0';

    final chips = [
      'Sessions: $totalSessions',
      'Completed sessions: $completedSessions',
      'Focus min: $totalFocusMinutes',
      'Avg session: $averageSessionMinutes min',
      'Disruptions: $totalDisruptions',
      'Tasks done: $completedTasks',
      'This period: $completedThisPeriod',
      'Early: $earlyTasks',
      'On time/early: $onTimeOrEarly',
      'Late: $lateTasks',
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: chips.map((label) {
        return Chip(label: Text(label));
      }).toList(),
    );
  }

  Widget _buildInsight(BroInsight insight) {
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () => _loadInsight(forceRefresh: true),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Bro’s Insight',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            insight.cached
                ? 'No new activity detected. Showing your latest saved insight.'
                : 'Fresh insight generated from your latest activity.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Chip(
                avatar: Icon(
                  insight.cached
                      ? Icons.check_circle_outline
                      : Icons.auto_awesome,
                  size: 18,
                ),
                label: Text(insight.cached ? 'Cached' : 'Fresh'),
              ),
              const SizedBox(width: 8),
              if (_isLoading && _insight != null)
                const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Period: ${_formatDate(insight.periodStart)} - ${_formatDate(insight.periodEnd)}',
            style: theme.textTheme.bodySmall,
          ),
          Text(
            'Generated: ${_formatDateTime(insight.generatedAt)}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_error != null) ...[
            Card(
              color: theme.colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _error!,
                  style: TextStyle(color: theme.colorScheme.onErrorContainer),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _sectionCard(
            title: insight.headline,
            icon: Icons.insights,
            child: Text(
              insight.summary.isEmpty
                  ? 'Not enough data yet. Complete tasks and focus sessions to unlock stronger insights.'
                  : insight.summary,
            ),
          ),
          _sectionCard(
            title: 'Productivity Snapshot',
            icon: Icons.analytics_outlined,
            child: _buildMetricChips(insight),
          ),
          _sectionCard(
            title: 'What You Did Well',
            icon: Icons.emoji_events_outlined,
            child: _bulletList(insight.wins),
          ),
          _sectionCard(
            title: 'Where You Can Improve',
            icon: Icons.trending_up,
            child: _bulletList(insight.improvementAreas),
          ),
          _sectionCard(
            title: 'Focus Session Analysis',
            icon: Icons.timer_outlined,
            child: Text(
              insight.focusSessionAnalysis.isEmpty
                  ? 'Not enough focus session data yet.'
                  : insight.focusSessionAnalysis,
            ),
          ),
          _sectionCard(
            title: 'Task Completion Analysis',
            icon: Icons.task_alt,
            child: Text(
              insight.taskCompletionAnalysis.isEmpty
                  ? 'Not enough completed task data yet.'
                  : insight.taskCompletionAnalysis,
            ),
          ),
          _sectionCard(
            title: 'Big Bro’s Recommendations',
            icon: Icons.lightbulb_outline,
            child: _bulletList(insight.recommendations),
          ),
          _sectionCard(
            title: 'Next Week Goal',
            icon: Icons.flag_outlined,
            child: Text(
              insight.nextWeekGoal.isEmpty
                  ? 'Complete at least one focus session and one task before your next insight.'
                  : insight.nextWeekGoal,
            ),
          ),
          _sectionCard(
            title: 'Big Bro Message',
            icon: Icons.sports_martial_arts,
            child: Text(
              insight.bigBroMessage.isEmpty
                  ? 'Lock in, lil bro. More data means better coaching.'
                  : insight.bigBroMessage,
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _isLoading
                ? null
                : () => _loadInsight(forceRefresh: true),
            icon: _isForceRefreshing
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            label: Text(
              _isForceRefreshing ? 'Refreshing...' : 'Refresh Insight',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tip: Bro’s Insight updates when your tasks or focus sessions change.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildEmptyOrError() {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.insights_outlined,
              size: 56,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load Bro’s Insight',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error ?? 'Something went wrong.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _isLoading
                  ? null
                  : () => _loadInsight(forceRefresh: true),
              icon: _isLoading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              label: Text(_isLoading ? 'Loading...' : 'Try again'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _insight == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _insight == null) {
      return _buildEmptyOrError();
    }

    final insight = _insight;

    if (insight == null) {
      return _buildEmptyOrError();
    }

    return _buildInsight(insight);
  }
}
