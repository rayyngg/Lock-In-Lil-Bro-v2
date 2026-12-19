import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:lock_in_lil_bro/models/task.dart';

class EditTaskDialog extends StatefulWidget {
  final Task task;

  const EditTaskDialog({
    super.key,
    required this.task,
  });

  @override
  State<EditTaskDialog> createState() => _EditTaskDialogState();
}

class _EditTaskDialogState extends State<EditTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _estimatedMinutesController = TextEditingController();

  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late TaskImportance _importance;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final localDueDate = widget.task.dueDate.toLocal();

    _nameController.text = widget.task.name;
    _estimatedMinutesController.text =
        widget.task.estimatedDuration.inMinutes.toString();

    _selectedDate = DateTime(
      localDueDate.year,
      localDueDate.month,
      localDueDate.day,
    );

    _selectedTime = TimeOfDay.fromDateTime(localDueDate);
    _importance = widget.task.importance;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _estimatedMinutesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 5),
    );

    if (picked == null) {
      return;
    }

    setState(() {
      _selectedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
      );
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );

    if (picked == null) {
      return;
    }

    setState(() {
      _selectedTime = picked;
    });
  }

  DateTime _combinedDueDateTime() {
    return DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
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
      final currentUser = Supabase.instance.client.auth.currentUser;

      if (currentUser == null) {
        throw Exception('You must be logged in to update tasks.');
      }

      await Supabase.instance.client
          .from('tasks')
          .update({
            'name': _nameController.text.trim(),
            'due_date': _combinedDueDateTime().toUtc().toIso8601String(),
            'importance': _importance.name,
            'estimated_minutes': estimatedMinutes,
          })
          .eq('id', widget.task.id!)
          .eq('user_id', currentUser.id)
          .select();

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update task: $error'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  String _importanceLabel(TaskImportance importance) {
    switch (importance) {
      case TaskImportance.low:
        return 'Low';
      case TaskImportance.medium:
        return 'Medium';
      case TaskImportance.high:
        return 'High';
    }
  }

  @override
  Widget build(BuildContext context) {
    final dueDateText =
        '${_selectedDate.month}/${_selectedDate.day}/${_selectedDate.year}';

    final dueTimeText = _selectedTime.format(context);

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
                decoration: const InputDecoration(
                  labelText: 'Task title',
                ),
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
                decoration: const InputDecoration(
                  labelText: 'Importance',
                ),
                items: TaskImportance.values.map((importance) {
                  return DropdownMenuItem(
                    value: importance,
                    child: Text(_importanceLabel(importance)),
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
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Due date'),
                subtitle: Text(dueDateText),
                trailing: const Icon(Icons.calendar_today),
                onTap: _isSaving ? null : _pickDate,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Due time'),
                subtitle: Text(dueTimeText),
                trailing: const Icon(Icons.access_time),
                onTap: _isSaving ? null : _pickTime,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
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
