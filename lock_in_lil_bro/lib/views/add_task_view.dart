import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/widget/schedule_fields.dart';

class AddTaskView extends StatefulWidget {
  const AddTaskView({super.key});

  @override
  State<AddTaskView> createState() => _AddTaskViewState();
}

class _AddTaskViewState extends State<AddTaskView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _estimatedController = TextEditingController();
  final _schedule = ScheduleSelection.now();
  TaskImportance _importance = TaskImportance.medium;

  @override
  void dispose() {
    _nameController.dispose();
    _estimatedController.dispose();
    super.dispose();
  }

  void _saveTask() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final estimatedHours = int.tryParse(_estimatedController.text.trim()) ?? 0;
    final task = Task(
      name: _nameController.text.trim(),
      dueDate: _schedule.value,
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
                  const FieldLabel('Task name'),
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
                  ScheduleFields(selection: _schedule, isTask: true),
                  const SizedBox(height: 14),
                  const FieldLabel('Importance'),
                  DropdownButtonFormField<TaskImportance>(
                    initialValue: _importance,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    items: TaskImportance.values.map((importance) {
                      return DropdownMenuItem(
                        value: importance,
                        child: Text(importance.label),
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
                  const FieldLabel('Estimated time (hours)'),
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
