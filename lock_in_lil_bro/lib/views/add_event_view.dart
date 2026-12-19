import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/event.dart';
import 'package:lock_in_lil_bro/widget/schedule_fields.dart';

class AddEventView extends StatefulWidget {
  final String profileId;

  const AddEventView({super.key, required this.profileId});

  @override
  State<AddEventView> createState() => _AddEventViewState();
}

class _AddEventViewState extends State<AddEventView> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final _schedule = ScheduleSelection.now();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _saveEvent() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final event = Event(
      name: _nameController.text.trim(),
      eventDate: _schedule.value,
      profileId: widget.profileId,
    );

    Navigator.of(context).pop(event);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create new event'),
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
                  const FieldLabel('Event name'),
                  TextFormField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: 'Event name',
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Please enter an event name.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  ScheduleFields(selection: _schedule, isTask: false),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: _saveEvent,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16.0),
                      child: Text('Save event'),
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
