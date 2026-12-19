import 'package:flutter/material.dart';

import 'package:lock_in_lil_bro/models/date_labels.dart';

class ScheduleSelection {
  ScheduleSelection.now() : date = DateTime.now(), time = TimeOfDay.now();

  ScheduleSelection.fromLocal(DateTime local)
    : date = DateUtils.dateOnly(local),
      time = TimeOfDay.fromDateTime(local);

  DateTime date;
  TimeOfDay time;

  DateTime get value =>
      DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class ScheduleFields extends StatefulWidget {
  const ScheduleFields({
    super.key,
    required this.selection,
    required this.isTask,
    this.editing = false,
    this.enabled = true,
  });

  final ScheduleSelection selection;
  final bool isTask;
  final bool editing;
  final bool enabled;

  @override
  State<ScheduleFields> createState() => _ScheduleFieldsState();
}

class _ScheduleFieldsState extends State<ScheduleFields> {
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final firstDate = widget.editing
        ? DateTime(widget.isTask ? 2020 : now.year - 1)
        : now.subtract(const Duration(days: 365));
    final lastDate = widget.editing
        ? DateTime(now.year + 5)
        : now.add(const Duration(days: 365 * 2));
    final picked = await showDatePicker(
      context: context,
      initialDate: widget.selection.date,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null && mounted) {
      setState(() => widget.selection.date = DateUtils.dateOnly(picked));
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: widget.selection.time,
    );
    if (picked != null && mounted) {
      setState(() => widget.selection.time = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = widget.isTask ? 'Due date' : 'Date';
    final timeLabel = widget.isTask ? 'Due time' : 'Time';
    final date = widget.selection.date.shortDate;
    final time = widget.selection.time.format(context);
    if (widget.editing) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(dateLabel),
            subtitle: Text(date),
            trailing: const Icon(Icons.calendar_today),
            onTap: widget.enabled ? _pickDate : null,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(timeLabel),
            subtitle: Text(time),
            trailing: const Icon(Icons.access_time),
            onTap: widget.enabled ? _pickTime : null,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FieldLabel(dateLabel),
        _pickerButton(date, _pickDate),
        const SizedBox(height: 14),
        FieldLabel(timeLabel),
        _pickerButton(time, _pickTime),
      ],
    );
  }

  Widget _pickerButton(String value, VoidCallback onPressed) {
    return InputDecorator(
      decoration: const InputDecoration(border: OutlineInputBorder()),
      child: TextButton(
        onPressed: onPressed,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              color: Theme.of(context).textTheme.bodyLarge?.color,
            ),
          ),
        ),
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key});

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
