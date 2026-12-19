import 'package:flutter/material.dart';
import 'package:lock_in_lil_bro/models/task.dart';

class AddTaskView extends StatefulWidget {
  const AddTaskView({super.key});

  @override
  State<AddTaskView> createState() => _AddTaskViewState();
}

class _AddTaskViewState extends State<AddTaskView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _estimatedController = TextEditingController();
  DateTime _dueDate = DateTime.now();
  TimeOfDay _dueTime = TimeOfDay.now();
  TaskImportance _importance = TaskImportance.medium;

  @override
  void dispose() {
    _nameController.dispose();
    _estimatedController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );

    if (selected != null) {
      setState(() {
        _dueDate = selected;
      });
    }
  }

  Future<void> _pickDueTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _dueTime,
    );

    if (selected != null) {
      setState(() {
        _dueTime = selected;
      });
    }
  }

  void _saveTask() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final estimatedHours = int.tryParse(_estimatedController.text.trim()) ?? 0;
    final task = Task(
      name: _nameController.text.trim(),
      dueDate: DateTime(
        _dueDate.year,
        _dueDate.month,
        _dueDate.day,
        _dueTime.hour,
        _dueTime.minute,
      ),
      importance: _importance,
      estimatedDuration: Duration(
        hours: estimatedHours > 0 ? estimatedHours : 1,
      ),
    );

    Navigator.of(context).pop(task);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create new task'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldLabel('Task name'),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: 'Task name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter a task name.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  const _FieldLabel('Due date'),
                  Row(
                    children: [
                      Expanded(
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                          child: TextButton(
                            onPressed: _pickDueDate,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${_dueDate.month}/${_dueDate.day}/${_dueDate.year}',
                                style: TextStyle(
                                  color: Theme.of(
                                    context,
                                  ).textTheme.bodyLarge?.color,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  const _FieldLabel('Due time'),
                  InputDecorator(
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    child: TextButton(
                      onPressed: _pickDueTime,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _dueTime.format(context),
                          style: TextStyle(
                            color: Theme.of(context).textTheme.bodyLarge?.color,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _FieldLabel('Importance'),
                  DropdownButtonFormField<TaskImportance>(
                    initialValue: _importance,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: TaskImportance.values.map((importance) {
                      return DropdownMenuItem(
                        value: importance,
                        child: Text(
                          importance == TaskImportance.low
                              ? 'Low'
                              : importance == TaskImportance.medium
                              ? 'Medium'
                              : 'High',
                        ),
                      );
                    }).toList(),
                    onChanged: (importance) {
                      if (importance != null) {
                        setState(() {
                          _importance = importance;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  const _FieldLabel('Estimated time (hours)'),
                  TextFormField(
                    controller: _estimatedController,
                    decoration: const InputDecoration(
                      hintText: 'Estimated time (hours)',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.number,
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Enter estimated hours.';
                      }
                      if (int.tryParse(value.trim()) == null) {
                        return 'Please enter a valid number.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _saveTask,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.0),
                      child: Text('Save task'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, bottom: 6),
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
