import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/task.dart';
import 'package:lock_in_lil_bro/services/task_repository.dart';
import 'package:lock_in_lil_bro/widget/schedule_fields.dart';

class EditTaskDialog extends StatefulWidget {
  final Task task;

  const EditTaskDialog({super.key, required this.task});

  @override
  State<EditTaskDialog> createState() => _EditTaskDialogState();
}

class _EditTaskDialogState extends State<EditTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _estimatedMinutesController = TextEditingController();

  late final ScheduleSelection _schedule;
  late TaskImportance _importance;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final localDueDate = widget.task.dueDate.toLocal();

    _nameController.text = widget.task.name;
    _estimatedMinutesController.text = widget.task.estimatedDuration.inMinutes
        .toString();

    _schedule = ScheduleSelection.fromLocal(localDueDate);
    _importance = widget.task.importance;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _estimatedMinutesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final estimatedMinutes =
          int.tryParse(_estimatedMinutesController.text.trim()) ?? 30;
      final saved = await TaskRepository().updateTaskDetails(
        taskId: widget.task.id,
        name: _nameController.text.trim(),
        dueDate: _schedule.value,
        importance: _importance,
        estimatedMinutes: estimatedMinutes,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(saved);
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update task: $error')));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Task'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Task title'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter a task title';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<TaskImportance>(
                initialValue: _importance,
                decoration: const InputDecoration(labelText: 'Importance'),
                items: TaskImportance.values.map((importance) {
                  return DropdownMenuItem(
                    value: importance,
                    child: Text(importance.label),
                  );
                }).toList(),
                onChanged: _isSaving
                    ? null
                    : (value) {
                        if (value == null) {
                          return;
                        }

                        setState(() {
                          _importance = value;
                        });
                      },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _estimatedMinutesController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Estimated minutes',
                ),
              ),
              const SizedBox(height: 12),
              ScheduleFields(
                selection: _schedule,
                isTask: true,
                editing: true,
                enabled: !_isSaving,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Save'),
        ),
      ],
    );
  }
}
