import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/services/event_repository.dart';
import 'package:lock_in_lil_bro/widget/schedule_fields.dart';

class EditEventDialog extends StatefulWidget {
  final Event event;

  const EditEventDialog({super.key, required this.event});

  @override
  State<EditEventDialog> createState() => _EditEventDialogState();
}

class _EditEventDialogState extends State<EditEventDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final EventRepository _eventRepository = EventRepository();

  late final ScheduleSelection _schedule;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    final localEventDate = widget.event.eventDate.toLocal();
    _nameController.text = widget.event.name;
    _schedule = ScheduleSelection.fromLocal(localEventDate);
  }

  @override
  void dispose() {
    _nameController.dispose();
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
      final updatedEvent = await _eventRepository.updateEventDetails(
        eventId: widget.event.id!,
        name: _nameController.text.trim(),
        eventDate: _schedule.value,
      );

      if (!mounted) {
        return;
      }

      Navigator.of(context).pop(updatedEvent);
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to update event: $error')));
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
      title: const Text('Edit Event'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Event title'),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Enter an event title';
                  }

                  return null;
                },
              ),
              const SizedBox(height: 12),
              ScheduleFields(
                selection: _schedule,
                isTask: false,
                editing: true,
                enabled: !_isSaving,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(null),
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
