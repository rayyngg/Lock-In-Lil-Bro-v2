import 'package:flutter/material.dart';
import 'package:lock_in_lil_bro/services/big_bro_ai_service.dart';
import 'package:lock_in_lil_bro/services/big_bro_task_service.dart';

class BigBroView extends StatefulWidget {
  const BigBroView({super.key, required this.onPlanAccepted});

  final Future<void> Function() onPlanAccepted;

  @override
  State<BigBroView> createState() => _BigBroViewState();
}

class _BigBroViewState extends State<BigBroView> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _revisionController = TextEditingController();

  final BigBroAiService _aiService = BigBroAiService();
  final BigBroTaskService _taskService = BigBroTaskService();

  String _importance = 'Medium';
  DateTime? _dueDate;

  bool _isGenerating = false;
  bool _isAccepting = false;
  Map<String, dynamic>? _plan;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _revisionController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: today,
      lastDate: DateTime(today.year + 5),
    );

    if (picked != null) {
      setState(() {
        _dueDate = picked;
      });
    }
  }

  Map<String, dynamic> _sanitizePlanDates(Map<String, dynamic> plan) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (_dueDate == null) {
      return plan;
    }

    final finalDueDate = DateTime(
      _dueDate!.year,
      _dueDate!.month,
      _dueDate!.day,
    );

    final sanitizedPlan = Map<String, dynamic>.from(plan);
    final subtasks = _extractSubtasks(sanitizedPlan);

    final sanitizedSubtasks = subtasks.map((subtask) {
      if (subtask is! Map) {
        return subtask;
      }

      final item = Map<String, dynamic>.from(subtask);

      final parsedDueDate = _parseDateOnly(item['due_date']);

      DateTime fixedDate = parsedDueDate ?? today;

      if (fixedDate.isBefore(today)) {
        fixedDate = today;
      }

      if (fixedDate.isAfter(finalDueDate)) {
        fixedDate = finalDueDate;
      }

      item['due_date'] = _formatDateOnly(fixedDate);

      return item;
    }).toList();

    sanitizedPlan['subtasks'] = sanitizedSubtasks;

    return sanitizedPlan;
  }

  DateTime? _parseDateOnly(dynamic value) {
    if (value == null) {
      return null;
    }

    final text = value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    try {
      final parsed = DateTime.parse(text);

      return DateTime(parsed.year, parsed.month, parsed.day);
    } catch (_) {
      return null;
    }
  }

  String _formatDateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> _generatePlan({String? revisionFeedback}) async {
    if (!_formKey.currentState!.validate()) return;

    if (_dueDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a due date.')),
      );
      return;
    }

    setState(() {
      _isGenerating = true;
    });

    try {
      final plan = await _aiService.generatePlan(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        importance: _importance,
        dueDate: _dueDate!,
        revisionFeedback: revisionFeedback,
        previousPlan: _plan,
      );

      final normalizedPlan = _normalizePlan(plan);
      final sanitizedPlan = _sanitizePlanDates(normalizedPlan);

      setState(() {
        _plan = sanitizedPlan;
      });

      if (revisionFeedback != null) {
        _revisionController.clear();
      }
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Big Bro could not generate a plan: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isGenerating = false;
        });
      }
    }
  }

  Future<void> _acceptPlan() async {
    final rawPlan = _plan;

    if (rawPlan == null) return;

    if (_dueDate == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Missing final due date.')));
      return;
    }

    final plan = _normalizePlan(rawPlan);
    final subtasks = _extractSubtasks(plan);

    if (subtasks.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid plan: no subtasks found.')),
      );
      return;
    }

    setState(() {
      _isAccepting = true;
    });

    try {
      await _taskService.insertGeneratedSubtasks(
        subtasks: subtasks,
        parentBigTaskTitle: _titleController.text.trim(),
        finalDueDate: _dueDate!,
      );

      await widget.onPlanAccepted();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Big Bro plan added to your tasks.')),
      );

      setState(() {
        _resetBigBroForm();
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save Big Bro tasks: $error')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isAccepting = false;
        });
      }
    }
  }

  void _resetBigBroForm() {
    _plan = null;
    _titleController.clear();
    _descriptionController.clear();
    _revisionController.clear();
    _dueDate = null;
    _importance = 'Medium';
  }

  Map<String, dynamic> _normalizePlan(Map<String, dynamic> rawPlan) {
    final nestedPlan = rawPlan['plan'];

    if (nestedPlan is Map<String, dynamic>) {
      return nestedPlan;
    }

    if (nestedPlan is Map) {
      return Map<String, dynamic>.from(nestedPlan);
    }

    final data = rawPlan['data'];

    if (data is Map<String, dynamic>) {
      return data;
    }

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return rawPlan;
  }

  List<dynamic> _extractSubtasks(Map<String, dynamic> plan) {
    final possibleKeys = ['subtasks', 'tasks', 'steps', 'milestones'];

    for (final key in possibleKeys) {
      final value = plan[key];

      if (value is List) {
        return value;
      }
    }

    return [];
  }

  Widget _buildPlanPreview() {
    final rawPlan = _plan!;
    final plan = _normalizePlan(rawPlan);
    final subtasks = _extractSubtasks(plan);

    final planTitle =
        plan['plan_title']?.toString() ??
        plan['title']?.toString() ??
        'Suggested Plan';

    final summary =
        plan['summary']?.toString() ??
        plan['description']?.toString() ??
        plan['overview']?.toString() ??
        '';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    planTitle,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _isGenerating || _isAccepting
                      ? null
                      : () {
                          setState(() {
                            _plan = null;
                            _revisionController.clear();
                          });
                        },
                  child: const Text('Clear'),
                ),
              ],
            ),

            const SizedBox(height: 8),

            if (summary.isNotEmpty) Text(summary),
            if (summary.isNotEmpty) const SizedBox(height: 16),

            if (subtasks.isNotEmpty)
              ...subtasks.map((item) {
                final subtask = Map<String, dynamic>.from(item as Map);

                final title =
                    subtask['title']?.toString() ??
                    subtask['name']?.toString() ??
                    'Untitled task';

                final description =
                    subtask['description']?.toString() ??
                    subtask['details']?.toString() ??
                    '';

                final dueDate = subtask['due_date']?.toString() ?? 'No date';

                final suggestedTime =
                    subtask['suggested_time']?.toString() ??
                    subtask['time']?.toString() ??
                    'No time';

                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.check_circle_outline),
                  title: Text(title),
                  subtitle: Text(
                    description.isEmpty
                        ? 'Due: $dueDate at $suggestedTime'
                        : '$description\nDue: $dueDate at $suggestedTime',
                  ),
                );
              })
            else
              const Text(
                'No subtasks were generated. Try changing the description.',
              ),

            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 12),

            TextField(
              controller: _revisionController,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Want a different plan?',
                hintText: 'Example: Make it easier and spread it out more.',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isGenerating || _isAccepting
                        ? null
                        : () async {
                            final feedback = _revisionController.text.trim();

                            if (feedback.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Tell Big Bro what to change.'),
                                ),
                              );
                              return;
                            }

                            await _generatePlan(revisionFeedback: feedback);
                          },
                    child: Text(_isGenerating ? 'Changing...' : 'Change plan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isGenerating || _isAccepting
                        ? null
                        : _acceptPlan,
                    child: Text(_isAccepting ? 'Saving...' : 'Use this plan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dueDateText = _dueDate == null
        ? 'No due date selected'
        : '${_dueDate!.year}-${_dueDate!.month.toString().padLeft(2, '0')}-${_dueDate!.day.toString().padLeft(2, '0')}';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Big Bro',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Describe a big task, and Big Bro will break it into smaller tasks.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),

          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Big task name',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a task name.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _descriptionController,
                  minLines: 4,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    labelText: 'Description / goals / milestones',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Describe the big task.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 12),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Importance',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _importance,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 18,
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Low', child: Text('Low')),
                    DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                    DropdownMenuItem(value: 'High', child: Text('High')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _importance = value;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(child: Text('Final due date: $dueDateText')),
                    TextButton(
                      onPressed: _isGenerating || _isAccepting
                          ? null
                          : _pickDueDate,
                      child: const Text('Choose date'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isGenerating || _isAccepting
                        ? null
                        : _generatePlan,
                    icon: const Icon(Icons.auto_awesome),
                    label: Text(
                      _isGenerating ? 'Big Bro is thinking...' : 'Ask Big Bro',
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          if (_plan != null) _buildPlanPreview(),
        ],
      ),
    );
  }
}
